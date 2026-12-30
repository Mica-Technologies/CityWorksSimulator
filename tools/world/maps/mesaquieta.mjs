// Mesa Quieta: a made-up desert region of the Southwest. A port and an old city on the coast, a resort corridor and
// walled suburbs on the slope east of it, and a highway town in the high desert, joined by one freeway.
//
// It learns from real places and copies none: only rounded figures (how far apart big streets lie, how many lanes they
// have, how deep the blocks are) were taken over, and every name is invented. The plan is drawn on a square grid, in
// meters, x to the east and z to the south; `warp` then bends it a little, so that no long street is dead straight.
import { rng, noise, Path, add, mul, dist, lerp, clamp, smooth, spline, right, hash2 } from '../util.mjs';

export const HALF = 6000;
const FWY_HALF = 19;
/** Where a corner store or a fuel station may stand. */
const STORES = ['downtown', 'urban', 'suburb', 'retail', 'office', 'industrial'];
const ANY = ['urban', 'office', 'suburb', 'industrial', 'retail'];
const CIVIC = ['urban', 'downtown', 'office', 'retail'], TOWNLY = ['urban', 'suburb', 'downtown', 'retail'];
const STORE_NAMES = [['Moth and Lantern Market', -2500, 1500], ['Tin Thimble Market', -3900, 900], ['Buttonhook Corner Store', -3300, 3000], ['Six Nopales Market', -1700, 700], ['Drowsy Lizard Market', 2300, 1500], ['Crooked Yucca Market', 3900, 700], ['Tumblecup Corner Store', 4400, 2900], ['Orecart Market', -900, -4700]];
const FUEL_NAMES = [['Cinderjack Fuel', -1700, 2100], ['Palofuego Fuel', -3500, 1300], ['Drywell Truck Stop', -1500, 4500], ['Cinderjack Fuel East', 2200, 2800], ['Palofuego Fuel Corridor', 3200, 500], ['Drywell Fuel', 4600, 1700], ['Cinderjack Fuel High Desert', -700, -4400], ['Drywell Fuel South', 3900, 4500]];

const wave = (t, amp, length, phase) => amp * Math.sin((t / length) * Math.PI * 2 + phase);
/** 1 on the map, falling to 0 at its edge: streets leave it at the very edge. */
const inner = (v) => 1 - Math.pow(Math.min(1, Math.abs(v) / HALF), 6);
/** From the drawing to the ground. Slopes stay under 1 in 60, or no building with a plan of its own would find a lot. */
export const warp = ([x, z]) => [x + (wave(z, 34, 5200, 0.8) + wave(z, 9, 1700, 2.1)) * inner(x), z + (wave(x, 24, 6400, 1.9) + wave(x, 5, 1900, 0.4)) * inner(z)];

// ---------------------------------------------------------------- where things are

/** Big streets down the map and across it. The old city has them 800 m apart. */
const CITY_X = [-4480, -3660, -2860, -2040, -1240, -420], CITY_Z = [0, 800, 1600, 2400, 3200, 4000];
const EAST_X = [1700, 2700, 3700, 4700, 5500], EAST_Z = [0, 800, 1600, 2400, 3200, 4000, 4800];
/** The highway town: its main street, and how far its grid of small blocks goes. */
const MAIN = -700, TOWN = { x0: -1460, x1: 60, z0: -5380, z1: -3960, w: 95, d: 100 };
/** The big streets with an interchange at the freeway, and where the highway from the high desert reaches it. */
const EXITS = [[4000, '2'], [2400, '4'], [800, '6'], [-3300, '11']], HIGHWAY_Z = -3300;

const FREEWAY = spline([[1240, -6300], [1150, -4900], [1010, -3300], [760, -1900], [800, -800], [900, 800], [940, 2400], [880, 4000], [760, 6300]], 170);
/** The freight line comes up from the docks between two big streets and leaves west along the foot of the hills. */
const RAIL = spline([[-930, 6300], [-880, 5000], [-820, 4300], [-820, 2400], [-820, 700], [-830, 60], [-960, -330], [-1330, -610], [-2000, -690], [-3600, -740], [-6300, -900]], 120);

/** The harbor lies south of its wharf, which runs from the edge of the map to just short of the railroad. */
const WHARF = 5430, HARBOR = { kind: 'harbor', name: 'Slackwater Basin', path: [[-6150, WHARF], [-1330, WHARF]], quay: [1960, 4780], out: 620 };
/** Tracks behind the wharf, where freight cars wait for a ship. They leave the railroad on a wide curve. */
const SPUR = [...spline([[-884, 5060], [-890, 5110], [-908, 5165], [-945, 5225], [-1000, 5280], [-1075, 5322], [-1170, 5346], [-1300, 5352]], 12), [-4300, 5352]];
/** What carries the rain, drawn the way it runs. Tinaja Wash comes down from the foothills and is a lined channel through the city. */
export const WASHES = [
	{ kind: 'wash', name: 'Tinaja Wash', how: { 'Old Grade Road': 'dip' }, path: spline([[-5200, -3300], [-3900, -2500], [-2500, -1900], [-1200, -1500], [-250, -1000], [215, -390]], 140) },
	{ kind: 'channel', name: 'Tinaja Channel', path: spline([[230, -350], [275, 200], [290, 800], [250, 2400], [290, 3900], [120, 5000], [-250, 6300]], 140) },
	// It goes under the freeway in pipes, from here to the head of the channel.
	{ kind: 'wash', name: 'Smoketree Wash', half: 9, path: spline([[5300, -2700], [4300, -2300], [3000, -1900], [1900, -1500], [1130, -1090]], 140) },
	{ kind: 'wash', name: 'Alkali Wash', half: 10, how: { '*': 'dip' }, path: spline([[-2900, -5500], [-2690, -5000], [-2620, -4400], [-2380, -3750]], 140) },
];

/** The roads that wind through the hills, by the places they go through. The ground is gentler beside them. */
const GRADE = [[-1640, 0], [-1650, -640], [-1760, -1250], [-1800, -1800], [-1420, -2330], [-1360, -2900], [-1240, -3330], [-960, -3545], [MAIN, -3560]];
const TANKS = [[-3260, 0], [-3260, -640], [-3180, -1150], [-3240, -1560], [-3420, -1900]];

/** What each square between the big streets is, west to east and north to south. */
const CITY = [
	['urban', 'urban', 'urban', 'office', 'rail'],
	['urban', 'urban', 'retail', 'urban', 'rail'],
	['urban', 'urban', 'downtown', 'urban', 'rail'],
	['urban', 'retail', 'urban', 'urban', 'rail'],
	['urban', 'urban', 'office', 'industrial', 'rail'],
];
const EAST = [
	['resort', 'resort', 'walled', 'walled'],
	['resort', 'resort', 'walled', 'walled'],
	['resort', 'resort', 'retail', 'walled'],
	['resort', 'resort', 'walled', 'walled'],
	['resort', 'office', 'walled', 'walled'],
	['open', 'walled', 'walled', 'open'],
];
const KIND = { rail: 'industrial', resort: 'retail', walled: 'suburb', open: 'rural' };
const between = (list, v) => { for (let i = 0; i + 1 < list.length; i++) if (v >= list[i] && v < list[i + 1]) return i; return -1; };

/** What the land is used for at a point. */
export function districtAt([x, z]) {
	let i = between(CITY_X, x), j = between(CITY_Z, z);
	if (i >= 0 && j >= 0) {
		// The big streets round downtown are too wide for its signals, which stand on posts at the corners.
		if (CITY[j][i] === 'downtown' && Math.min(x - CITY_X[i], CITY_X[i + 1] - x, z - CITY_Z[j], CITY_Z[j + 1] - z) < 62) return 'urban';
		return KIND[CITY[j][i]] || CITY[j][i];
	}
	if (x > -4700 && x < CITY_X[5] && z >= 4000 && z < 5800) return 'industrial';
	// A strip of shops and yards along the outer side of the last big street, and at the exits.
	if (z > -60 && z < 4060 && ((x >= -420 && x < -330) || (x > -4560 && x <= -4480))) return 'urban';
	if (x > 1120 && x < 1700 && EXITS.some(([q]) => Math.abs(q - z) < 260)) return 'retail';
	i = between(EAST_X, x); j = between(EAST_Z, z);
	if (i >= 0 && j >= 0) return KIND[EAST[j][i]] || EAST[j][i];
	if (x > TOWN.x0 - 60 && x < TOWN.x1 + 60 && z > TOWN.z0 - 60 && z < TOWN.z1 + 60) {
		const off = Math.abs(x - MAIN), way = Math.abs(z + 4670);
		return off < 110 && way < 260 ? 'downtown' : off < 60 && way < 620 ? 'retail' : off < 330 ? 'urban' : 'suburb';
	}
	return 'rural';
}

/** The same for the style alone, which knows more kinds of land than the game does. */
export function landAt(p) {
	const [x, z] = p, d = districtAt(p);
	if (x < CITY_X[5] && z >= 4000 && z < 5800 && d === 'industrial') return 'port';
	if (z < TOWN.z1 + 60 && d !== 'rural') return 'highway';
	const i = between(EAST_X, x), j = between(EAST_Z, z);
	// The hotels stand along both sides of the Mile. Behind them come shops and offices, by turns.
	if (i >= 0 && j >= 0 && EAST[j][i] === 'resort') return Math.abs(x - EAST_X[1]) < 500 ? 'resort' : (i + Math.floor(z / 400)) % 3 ? 'retail' : 'office';
	return d;
}
/** Green along the washes, where the water stays longest: in the hills, and less of it down in the city. */
export const damp = ([x, z]) => {
	let most = 0;
	for (const w of WASHES) most = Math.max(most, (1 - smooth(w.half ? w.half * 2 : 30, 75, nearest(w.path, x, z))) * lerp(0.7, 0.25, smooth(-1200, 0, z)));
	return most;
};
/** Mountains past the edge all round but in the south-west, where the sea is. The angle runs from east by south. */
export const ridge = (a) => {
	const t = ((a * 180) / Math.PI + 360) % 360, sea = smooth(78, 100, t) * (1 - smooth(172, 192, t));
	return (1 - sea) * (0.65 + 0.6 * Math.max(0, -Math.sin(a)));
};

// ---------------------------------------------------------------- the lie of the land

const nearest = (path, x, z) => {
	let best = 1e18;
	for (let i = 0; i + 1 < path.length; i++) {
		const [ax, az] = path[i], bx = path[i + 1][0] - ax, bz = path[i + 1][1] - az, t = clamp(((x - ax) * bx + (z - az) * bz) / (bx * bx + bz * bz), 0, 1);
		const u = x - ax - bx * t, v = z - az - bz * t, d = u * u + v * v;
		if (d < best) best = d;
	}
	return Math.sqrt(best);
};
const box = (path, room) => [Math.min(...path.map((p) => p[0])) - room, Math.min(...path.map((p) => p[1])) - room, Math.max(...path.map((p) => p[0])) + room, Math.max(...path.map((p) => p[1])) + room];
const BENDS = [GRADE, TANKS].map((q) => spline(q.map(warp), 60));
/** How far to each side of a wash the land leans toward it. */
const VALLEY = 300;
const WASH_BOX = WASHES.map((w) => box(w.path, VALLEY));

/**
 * The big lines that cross the region, in the open strip between the wash and the freeway: two of towers from edge to edge, and one of
 * steel poles that goes into the ground at the north of the city, where all three are held by dead-end towers close together.
 * Beside the highway in the high desert goes a tall line of wood, a small old one behind it, and in that two decks with transformers.
 */
const TOWERS = {
	paths: { strip: [[545, -5985], [455, -2500], [560, -330], [535, 3000], [455, 5985]] },
	lines: [
		{ path: 'strip', off: 64, span: 285, kinds: ['peak', 'peak', 'flat', 'flat'], turn: 'stop', w: 0.017, track: -34 },
		{ path: 'strip', off: 0, span: 330, kinds: ['waist'], turn: 'waist_stop', w: 0.017, twin: 0.42 },
		{ path: 'strip', off: -56, last: 2, span: 215, kinds: ['steel', 'steel_dark'], under: ['steel_stop', 'cables'], w: 0.015 },
		{ along: 'State Highway', from: 1850, to: 5900, off: -27, span: 78, kinds: [['bent', 'swept', 'swept']], w: 0.011 },
		{ along: 'State Highway', from: 1880, to: 5300, off: -58, span: 62, kinds: ['old'], stops: [{ k: 9, kind: 'platform_big' }, { k: 10, kind: 'platform_small' }], w: 0.008 },
	],
};

/** The sea, in the map's own heights. radio_map.mjs puts no mast on ground under 45, so the whole map lies this high. */
const SEA = 44;
/** A coast plain, a long gentle slope to the east, and north of it the grade up to the high desert. */
function land(x, z) {
	const inland = Math.max(0, 5100 - Math.max(z, -900));
	let y = SEA + 3.2 + inland * 0.0075 + clamp(x - 1000, 0, 4600) * 0.0035;
	// 2.3 km at about 5.5 %, then a high plain that hardly slopes.
	const up = clamp((-900 - z) / 2300, 0, 1);
	y += 128 * lerp(up, up * up * (3 - 2 * up), 0.35) + Math.max(0, -3200 - z) * 0.003;
	const wild = Math.max(smooth(-200, -1300, z) * smooth(-4000, -3000, z), smooth(5000, 5700, x), smooth(-4600, -5200, x) * smooth(4000, 2500, z));
	const rough = z < 0 && z > -3700 && x < -400 && x > -4200 ? smooth(40, 330, Math.min(nearest(BENDS[0], x, z), nearest(BENDS[1], x, z))) : 1;
	y += (noise(x / 900, z / 900, 5) - 0.5) * lerp(3.2, 15, wild * rough) + (noise(x / 260, z / 260, 9) - 0.5) * lerp(0.35, 4.5, wild * rough);
	// Bare mountains round the edges, with gaps where the roads and the railroad leave.
	const west = smooth(-4750, -6000, x) * smooth(300, -500, z), foothills = smooth(-2500, -5200, x) * smooth(-1000, -1900, z) * smooth(-4300, -3500, z);
	const east = smooth(5560, 6000, x), north = Math.max(smooth(-1900, -4200, x) * smooth(-4800, -5900, z), smooth(1700, 3200, x) * smooth(-1700, -4200, z));
	const pass = (d, a, b) => smooth(a, b, Math.abs(d));
	let rise = Math.max(west * 210, foothills * 190, east * 120, north * 260) * lerp(0.6, 0.45 + 0.55 * noise(x / 640, z / 640, 21) + 0.35 * Math.abs(noise(x / 210, z / 210, 22) - 0.5), rough);
	rise *= pass(z + 860, 90, 420) * pass(z + 4670, 90, 420) * pass(z + 3300, 90, 480) * pass(z, 70, 300) * pass(z - 2400, 70, 300) * pass(z - 4000, 70, 300);
	y += rise;
	return y;
}
/** The height of the land along each wash, made to fall all the way: water does not run uphill. */
const RUNS = WASHES.map((w) => { let low = 1e9; return w.path.map(([x, z], i) => { low = Math.min(low - (i ? 0.1 : 0), land(x, z)); return low; }); });
/** Flat blocks that sag in the middle, some 50 cm: water stands there after a hard rain, and the street is closed. */
const DIPS = [[-3993, 377], [-4302, 1178], [-3890, 1178], [-4227, 1977], [-4250, 2777], [-4146, 3578], [-2709, 1980], [-2588, 1715], [-2616, 2115], [-997, -5008], [-1003, -4656], [-1004, -4305]];
function hill(x, z) {
	let y = land(x, z);
	for (const [a, b] of DIPS) if (Math.abs(x - a) < 38 && Math.abs(z - b) < 38) y -= 0.55 * (1 - smooth(4, 38, Math.hypot(x - a, z - b)));
	for (const [k, w] of WASHES.entries()) {
		const b = WASH_BOX[k];
		if (x < b[0] || z < b[1] || x > b[2] || z > b[3]) continue;
		let best = 1e18, run = 0;
		for (let i = 0; i + 1 < w.path.length; i++) {
			const [ax, az] = w.path[i], bx = w.path[i + 1][0] - ax, bz = w.path[i + 1][1] - az, t = clamp(((x - ax) * bx + (z - az) * bz) / (bx * bx + bz * bz), 0, 1), d = Math.hypot(x - ax - bx * t, z - az - bz * t);
			if (d < best) { best = d; run = lerp(RUNS[k][i], RUNS[k][i + 1], t); }
		}
		y = lerp(run, y, smooth(20, VALLEY, best));
	}
	return y;
}

// ---------------------------------------------------------------- names

/** A few words for each part of town, so that an address on the radio says where it is. */
const SPANISH = ['Acequia', 'Adobe', 'Alondra', 'Brisa', 'Cantera', 'Cosecha', 'Farol', 'Golondrina', 'Herradura', 'Lagartija', 'Molino', 'Nopal', 'Olvido', 'Pedernal', 'Salina', 'Tejado', 'Tinaja', 'Veleta', 'Yunque', 'Candela'];
const WAYS = ['Calle', 'Camino', 'Vereda', 'Paseo'];
const NUMBERS = ['First', 'Second', 'Third', 'Fourth', 'Fifth', 'Sixth', 'Seventh', 'Eighth', 'Ninth', 'Tenth', 'Eleventh', 'Twelfth', 'Thirteenth', 'Fourteenth', 'Fifteenth', 'Sixteenth', 'Seventeenth', 'Eighteenth', 'Nineteenth', 'Twentieth'];
const DESERT = ['Agave', 'Bajada', 'Bursage', 'Caliche', 'Catclaw', 'Chuparosa', 'Creosote', 'Dust Devil', 'Ironwood', 'Jackrabbit', 'Ocotillo', 'Playa', 'Roadrunner', 'Saltbush', 'Smoketree', 'Verdin', 'Brittlebush', 'Cholla', 'Datura', 'Ephedra', 'Fairy Duster', 'Globemallow', 'Hopsage', 'Indigo Bush', 'Jojoba', 'Kestrel', 'Lupine', 'Night Lizard', 'Paloverde', 'Quartzite', 'Rabbitbrush', 'Sand Verbena', 'Tortoise', 'Yucca', 'Thistle', 'Gecko', 'Desert Willow', 'Mudstone', 'Sandstone', 'Dry Creek', 'Cactus Wren', 'Flatrock', 'Long Shadow', 'Moonstone', 'Nighthawk', 'Red Bluff', 'Sidewinder', 'Tumbleweed', 'Whiptail', 'Burrowing Owl'];
const DESERT_ENDS = ['Way', 'Trail', 'Street', 'Lane'];
const MINING = ['Adit', 'Borax', 'Carbide', 'Drift', 'Gangue', 'Headframe', 'Hopper', 'Orecart', 'Pickaxe', 'Powderhouse', 'Tailings', 'Winze', 'Lantern', 'Crosscut', 'Dynamo', 'Flume', 'Galena', 'Hoist', 'Ledge', 'Mule Team', 'Prospect Pit', 'Timberman', 'Vein', 'Windlass', 'Stamp Mill', 'Ore Bin', 'Shaker', 'Muck'];
const TRACKS = ['Ballast', 'Boxcar', 'Brakeman', 'Caboose', 'Coupler', 'Fishplate', 'Highball', 'Roundhouse', 'Semaphore', 'Switchstand'];

// ---------------------------------------------------------------- the street plan

// The median leaves a nose beside a left-turn lane that is wide enough for a sign with a foot to spare on both sides.
const MEDIAN = { median: true, c: 2.22, w: 3.3 };
/** Classes of big street, by what they are for. `vol`, cars a day, is also how many the game puts on them round a player: it
 * stays at the low end of what such streets carry, as big streets lie closer together here than on the first map. */
const BIG = {
	avenue: { ...MEDIAN, n: 3, mph: 35, vol: 21000 },
	boulevard: { ...MEDIAN, n: 2, mph: 35, vol: 16500 },
	plain: { n: 2, w: 3.3, c: 1.65, mph: 35, vol: 14500 },
	mile: { ...MEDIAN, n: 4, c: 2.5, lefts: 2, mph: 35, vol: 32000 },
	cross: { ...MEDIAN, n: 3, c: 2.5, lefts: 2, mph: 45, vol: 24000, w: 3.5 },
	parkway: { ...MEDIAN, n: 3, c: 2.45, mph: 45, vol: 19000, w: 3.5 },
	docks: { ...MEDIAN, n: 3, w: 3.7, mph: 35, vol: 19000 },
};
const CITY_NS = [['Pedernal Avenue', 'plain'], ['Salina Avenue', 'boulevard'], ['Golondrina Avenue', 'plain'], ['Tejado Avenue', 'avenue'], ['Yunque Avenue', 'plain'], ['Roundhouse Road', 'avenue']];
/** Streets across: the ones on the west side and east of the freeway are the same street, with more room out there. */
const ACROSS = { 0: 'Acequia Road', 800: 'Ocotillo Road', 1600: 'Molino Road', 2400: 'Paloverde Road', 3200: 'Cantera Road', 4000: 'Harborside Road', 4800: 'Saltbush Road' };
const EAST_NS = [['Switchback Road', 'parkway'], ['Candela Mile', 'mile'], ['Moonrise Drive', 'cross'], ['Smoketree Road', 'parkway'], ['Foothill Edge Road', 'parkway']];

export function makePlan(seed) {
	const R = rng(seed), nodes = [], edges = [], at = new Map();
	const key = (x, z) => `${Math.round(x)},${Math.round(z)}`;
	const node = (raw, more = {}) => { nodes.push({ id: nodes.length, raw, p: warp(raw), ...more }); return nodes.length - 1; };
	const cross = (x, z) => { const k = key(x, z); if (!at.has(k)) at.set(k, node([x, z])); return at.get(k); };
	const edge = (a, b, cls, name, more = {}) => { if (a !== b) edges.push({ a, b, cls, name, pts: more.pts || [nodes[a].p, nodes[b].p], ...more }); };

	// Every straight street is drawn as a line; where two lines meet there is a junction.
	const lines = [];
	const line = (down, c, from, to, cls, name, more = {}) => { lines.push({ down, c, from: Math.min(from, to), to: Math.max(from, to), cls, name, more }); };
	const ns = (x, z0, z1, cls, name, more) => line(true, x, z0, z1, cls, name, more), ew = (z, x0, x1, cls, name, more) => line(false, z, x0, x1, cls, name, more);
	const big = (kind) => ({ set: BIG[kind], arterial: true });

	// ------------------------------------------------------------ the old city
	CITY_X.forEach((x, i) => ns(x, 0, 4000, 'major', CITY_NS[i][0], big(CITY_NS[i][1])));
	// How many lanes a street has stays the same all the way across the map: the build has no way yet to end one.
	const west = { 0: 'avenue', 800: 'avenue', 1600: 'plain', 2400: 'avenue', 3200: 'boulevard', 4000: 'docks' };
	for (const z of CITY_Z) {
		const gate = z === 0 || z === 2400 || z === 4000;
		ew(z, gate ? -HALF : CITY_X[0], CITY_X[5], 'major', ACROSS[z], big(west[z]));
		// Two of them end short of the freeway, and other streets go on from its far side.
		if (z !== 1600 && z !== 3200) ew(z, CITY_X[5], EAST_X[0], 'major', ACROSS[z], big('parkway'));
	}
	// Collectors half way between the big streets. Downtown they are its main streets.
	// Two of the nine are too quiet for signals of their own, which keeps the old city at five or six to the square kilometer.
	const CALM = { set: { vol: 3000 } };
	const midX = CITY_X.slice(0, 4).map((x, i) => (x + CITY_X[i + 1]) / 2), midZ = CITY_Z.slice(0, 5).map((z) => z + 400);
	const spanish = (() => { let k = 0; return () => { const n = `${WAYS[(k + Math.floor(k / SPANISH.length)) % 4]} ${SPANISH[(k * 7 + 3) % SPANISH.length]}`; k++; return n; }; })();
	const cityRows = [134, 267, 534, 667];
	let numbered = 0;
	const cityCell = (i, j) => (i < 0 || j < 0 || i > 4 || j > 4 ? '' : CITY[j][i]);
	const core = (i, j) => cityCell(i, j) === 'downtown';
	midX.forEach((x, i) => {
		const name = spanish();
		if (i === 2) { ns(x, 0, 4000, 'main', name, { set: {}, arterial: true }); return; }
		for (let j = 0; j < 5; j++) ns(x, CITY_Z[j], CITY_Z[j + 1], 'collector', name, i === 0 ? CALM : {});
	});
	midZ.forEach((z, j) => {
		const name = `${NUMBERS[j * 3 + 1]} Street`;
		for (let i = 0; i < 4; i++) ew(z, CITY_X[i], CITY_X[i + 1], core(i, j) ? 'core' : 'collector', name, j === 3 ? CALM : {});
		// By the railroad there are yards: a street on each side of the track, and none across it but the big ones.
		ew(z, CITY_X[4], -1040, 'industrial', `${TRACKS[j]} Street`, { set: { vol: 2400 } });
		ew(z, -600, CITY_X[5], 'industrial', `${TRACKS[j + 5]} Street`, { set: { vol: 2400 } });
		for (const [x, n] of [[-1040, 'Gandy Avenue'], [-600, 'Tie Plate Avenue']]) ns(x, CITY_Z[j], CITY_Z[j + 1], 'industrial', n, { set: { vol: 2400 }, turns: true });
	});
	// Small streets: names run through from square to square, as they do in a city laid out at once.
	for (let i = 0; i < 4; i++) {
		const x0 = CITY_X[i], w = CITY_X[i + 1] - x0, cols = [1, 2, 3, 5, 6, 7].map((k) => x0 + (w * k) / 8), names = cols.map(spanish);
		for (let j = 0; j < 5; j++) {
			const kind = cityCell(i, j), z0 = CITY_Z[j];
			if (kind === 'office' || kind === 'retail' || kind === 'industrial') continue;
			const town = kind === 'downtown';
			cols.forEach((x, k) => {
				// Only the middle one of three comes out on the big street; the others end at the first street behind it.
				const all = town || k === 1 || k === 4, drop = !town && R() < 0.1 ? 1 + Math.floor(R() * 2) : -1, zs = [0, 134, 400, 667, 800];
				for (let q = 0; q < 4; q++) if (q !== drop && (all || (q > 0 && q < 3))) ns(x, z0 + zs[q], z0 + zs[q + 1], town ? (k === 1 || k === 4 ? 'core' : 'side') : 'local', names[k], { turns: k === 1 || k === 4 });
			});
			cityRows.forEach((dz, k) => {
				const name = `${NUMBERS[j * 3 + (k < 2 ? 0 : 2)]} ${k % 2 ? 'Place' : 'Street'}`;
				ew(z0 + dz, x0, x0 + w, town ? 'side' : 'local', name, { turns: k === 1 || k === 2 });
			});
			// Alleys behind the houses, from one small street to the next.
			if (!town) for (const [a, b] of [[134, 267], [534, 667]]) for (let k = 0; k < 8; k++) if (hash2(i * 8 + k, j * 2 + (a > 400 ? 1 : 0), 4) < 0.75) ns(x0 + (w * (k + 0.5)) / 8, z0 + a, z0 + b, 'alley', '');
		}
	}

	// ------------------------------------------------------------ the port
	// Trucks from every gate come out on Longshore Way, so it has signals where the gate streets cross it.
	const gate = { set: { vol: 9000, r: 18 } }, GATES = 5260;
	ew(4560, -4070, -600, 'industrial', 'Longshore Way', gate);
	ew(4960, -4070, -1340, 'industrial', 'Capstan Way');
	ns(-600, 4000, 4560, 'industrial', 'Tie Plate Avenue');
	[[-4070, 'Bollard Street', 4000, GATES], [-3260, 'Hawser Street', 4000, GATES], [-2640, 'Dunnage Street', 4560, GATES], [-1640, 'Fairlead Street', 4000, GATES]].forEach(([x, n, a, b]) => ns(x, a, b, 'industrial', n, gate));

	// ------------------------------------------------------------ the resort corridor and the suburbs
	// Half way along three of the long blocks people cross the Mile at a light of their own.
	const WALKS = [[1000, 'Lantern Walk'], [2200, 'Comet Walk'], [3400, 'Fern Walk']];
	const wide = { 0: 'parkway', 800: 'cross', 1600: 'parkway', 2400: 'cross', 3200: 'parkway', 4000: 'cross', 4800: 'parkway' };
	EAST_X.forEach((x, i) => ns(x, 0, i === 1 || i === 3 ? HALF : i === 2 ? 4800 : 4000, 'major', EAST_NS[i][0], big(EAST_NS[i][1])));
	for (const z of EAST_Z) ew(z, z === 4800 ? EAST_X[1] : EAST_X[0], z === 0 || z === 2400 || z === 4000 ? HALF : z === 4800 ? EAST_X[3] : EAST_X[4], 'major', { 1600: 'Ironwood Road', 3200: 'Catclaw Road' }[z] || ACROSS[z], big(wide[z]));
	let desert = 0;
	const sandy = () => { const k = desert++; return `${DESERT[(k * 11) % DESERT.length]} ${DESERT_ENDS[(k + Math.floor(k / DESERT.length)) % 4]}`; };
	const showy = ['Afterglow Drive', 'Confetti Drive', 'Encore Lamp Drive', 'Gilded Fern Drive', 'Paper Lantern Drive', 'Starlit Drive', 'Velvet Rope Drive', 'Marquee Drive'];
	for (let j = 0; j < EAST.length; j++) for (let i = 0; i < 4; i++) {
		const kind = EAST[j][i], x0 = EAST_X[i], z0 = EAST_Z[j], w = EAST_X[i + 1] - x0, xm = x0 + w / 2, r = rng(seed * 31 + j * 57 + i);
		if (kind === 'open') continue;
		if (kind !== 'walled') {
			// Superblocks: one street through the middle each way, and nothing inside them. The one that goes north is wide
			// enough for both directions to move over past road work.
			ns(xm, z0, z0 + 800, 'minor', ['Encore Lamp Drive', 'Starlit Drive', 'Marquee Drive', 'Gilded Fern Drive'][i], { set: { vol: 6000 } });
			ew(z0 + 400, x0, x0 + w, 'collector', showy[(j * 2) % 8 === 2 ? 1 : (j * 2) % 8 === 0 ? 0 : (j * 2) % 8 === 4 ? 4 : 6]);
			continue;
		}
		// A walled suburb: two ways in, a street inside that joins them round a corner, and dead ends off it.
		const jog = 70 + r() * 60, up = xm - jog, down = xm + jog, quiet = i !== 3 || j !== 1, set = { vol: quiet ? 2600 : 5200 };
		const spine = sandy(), more = { set, turns: true };
		ns(up, z0, z0 + 400, 'collector', spine, more);
		ns(down, z0 + 400, z0 + 800, 'collector', spine, more);
		ew(z0 + 400, x0 + 85, x0 + w - 85, 'local', sandy());
		for (const rows of [[86, 164, 242, 320], [480, 558, 636, 714]]) {
			const a = x0 + 75 + r() * 30, b = x0 + w - 75 - r() * 30, loop = [r() < 0.5, r() < 0.5], end = [a + 60, b - 60];
			for (const dz of rows) ew(z0 + dz, a, b, 'local', sandy());
			// Here and there the ends are joined, so that not every street is a dead end.
			loop.forEach((yes, k) => { if (yes) ns(end[k], z0 + rows[0], z0 + rows[3], 'local', sandy()); });
		}
	}

	// ------------------------------------------------------------ the highway town
	const highway = (mph) => ({ set: { n: 2, w: 3.5, c: 1.8, mph, vol: 14000 }, arterial: true });
	// In the middle of the town cars park along it, and it has a lane to turn left.
	const slow = { set: { mph: 25, vol: 14000, close: true }, arterial: true };
	const steps = [-HALF, -5570, -5290, -4930, -4410, -4050, -3770, -3560], marks = [55, 45, 35, 25, 35, 45, 55];
	marks.forEach((mph, k) => ns(MAIN, steps[k], steps[k + 1], mph === 25 ? 'main' : 'major', mph === 55 ? 'State Highway' : 'Main Street', mph === 25 ? slow : highway(mph)));
	const cols = Math.round((TOWN.x1 - TOWN.x0) / TOWN.w);
	let mine = 0;
	const dug = (end) => `${MINING[mine++ % MINING.length]} ${end}`;
	// Rows of the town meet the highway at the same places where its speed changes, so that the signs stand at corners.
	const rowZ = [-5290, -5190, -5110, -5020, -4930, -4830, -4750, -4670, -4590, -4510, -4410, -4320, -4230, -4140, -4050];
	rowZ.forEach((z, k) => {
		const reach = 1 - 0.35 * Math.abs(k - 7) / 7, a = MAIN - Math.round(((MAIN - TOWN.x0) / TOWN.w) * reach) * TOWN.w, b = MAIN + Math.round(((TOWN.x1 - MAIN) / TOWN.w) * reach) * TOWN.w;
		if (z === -4670) { ew(z, -HALF, a, 'collector', 'Alkali Ford Road'); ew(z, a, b, 'collector', 'Assay Street'); return; }
		if (k === 3 || k === 11) { ew(z, a, b, 'collector', k === 3 ? 'Tramway Street' : 'Headgate Street', { set: { vol: 4200 } }); return; }
		ew(z, a, b, 'local', dug('Street'));
	});
	for (let k = 0; k <= cols; k++) {
		const x = MAIN + (k - Math.round((MAIN - TOWN.x0) / TOWN.w)) * TOWN.w;
		// One street is left out, so that there is a block long enough for the fire station.
		if (x === MAIN || x === MAIN + 3 * TOWN.w) continue;
		const far = Math.abs(x - MAIN) / 760, cut = far > 0.75 ? 4 : far > 0.45 ? 2 : 0;
		ns(x, rowZ[cut], rowZ[rowZ.length - 1 - cut], Math.abs(x - MAIN) === TOWN.w * 4 ? 'collector' : 'local', dug('Avenue'), Math.abs(x - MAIN) === TOWN.w * 4 ? { set: { vol: 3000 } } : {});
	}

	// ------------------------------------------------------------ where the lines meet
	const splits = lines.map(() => new Set());
	for (const [i, l] of lines.entries()) {
		splits[i].add(l.from); splits[i].add(l.to);
		if (l.name === 'Candela Mile') for (const [z] of WALKS) splits[i].add(z);
		for (const m of lines) if (m.down !== l.down && m.c >= l.from - 0.5 && m.c <= l.to + 0.5 && l.c >= m.from - 0.5 && l.c <= m.to + 0.5) splits[i].add(Math.abs(m.c - l.from) < 0.5 ? l.from : Math.abs(m.c - l.to) < 0.5 ? l.to : m.c);
	}
	// The ramps of the diamonds come out on the big streets a little to each side of the freeway.
	const F = new Path(FREEWAY), ramps = [];
	const alongFreeway = (p) => { let best = 0, d = 1e18; for (let s = 0; s < F.length; s += 2) { const q = dist(F.at(s), p); if (q < d) { d = q; best = s; } } return best; };
	const exitLine = (z) => lines.findIndex((l) => !l.down && l.c === z && l.from < 700 && l.to > 1200);
	// The highway from the town runs east to the freeway, and past it into the open desert.
	ew(HIGHWAY_Z, -60, HALF, 'major', 'State Highway', { ...highway(55), set: { ...highway(55).set, ...MEDIAN, w: 3.5, mph: 45, vol: 13000 } });
	splits.push(new Set([-60, 2400, 4200, HALF]));
	for (const [z, number] of EXITS) {
		const i = exitLine(z);
		let x = 900;
		for (let k = 0; k < 4; k++) x = F.at(alongFreeway(warp([x, z])))[0] - (warp([x, z])[0] - x);
		for (const side of [-92, 92]) { splits[i].add(Math.round(x + side)); ramps.push([Math.round(x + side), z, number]); }
	}
	lines.forEach((l, i) => {
		const cuts = [...splits[i]].sort((a, b) => a - b), ids = cuts.map((t) => (l.down ? cross(l.c, t) : cross(t, l.c)));
		for (let k = 1; k < ids.length; k++) edge(ids[k - 1], ids[k], l.cls, l.name, { ...l.more, ...(l.more.set && { set: { ...l.more.set } }) });
	});

	for (const [z, name] of WALKS) nodes[cross(EAST_X[1], z)].crossing = name;
	// Each street down to the wharf ends at the gate of a terminal.
	for (const x of [-4070, -3260, -2640, -1640]) Object.assign(nodes[cross(x, GATES)], { gate: true, portal: 'terminal' });

	// ------------------------------------------------------------ the roads that wind
	const wind = (pts, cls, name, more) => {
		// In pieces of half a kilometer or so: one node at each place given.
		const all = pts.map(warp), curve = new Path(spline(all)), ids = pts.map((p) => cross(...p)), marksAt = all.map((p) => { let best = 0, d = 1e18; for (let s = 0; s <= curve.length; s += 2) { const q = dist(curve.at(s), p); if (q < d) { d = q; best = s; } } return best; });
		marksAt[0] = 0; marksAt[marksAt.length - 1] = curve.length;
		for (let k = 1; k < ids.length; k++) { const piece = curve.slice(marksAt[k - 1], marksAt[k]); piece[0] = nodes[ids[k - 1]].p; piece[piece.length - 1] = nodes[ids[k]].p; edge(ids[k - 1], ids[k], cls, name, { ...more, pts: piece }); }
	};
	wind([[MAIN, -3560], [MAIN + 6, -3500], [-520, -3340], [-60, HIGHWAY_Z]], 'major', 'State Highway', highway(45));
	// The old road up the grade, from before there was a freeway: the only other way between the city and the town.
	wind(GRADE, 'minor', 'Old Grade Road', { set: { mph: 45, vol: 8000 }, arterial: true });
	// Up to the tanks and the radio mast in the foothills.
	wind(TANKS, 'collector', 'Tailings Grade', {});

	// ------------------------------------------------------------ ramps
	for (const [x, z, number] of ramps) for (const off of [true, false]) {
		const id = cross(x, z), n = nodes[id].p, s0 = alongFreeway(n), way = F.dir(s0), out = mul(right(way), dist(add(F.at(s0), right(way)), n) < dist(F.at(s0), n) ? 1 : -1);
		// Traffic keeps right: on the right of the way the line runs it goes with it.
		const withLine = out[0] * right(way)[0] + out[1] * right(way)[1] > 0, towards = withLine === off ? -1 : 1;
		const lane = (d, o) => { const s = s0 + towards * d; return add(F.at(s), mul(mul(right(F.dir(s)), withLine ? 1 : -1), o)); };
		const pts = spline([n, add(n, mul(way, towards * 38)), lane(140, FWY_HALF + 34), lane(250, FWY_HALF + 7), lane(330, FWY_HALF - 2.5)]);
		nodes.push({ id: nodes.length, raw: pts[pts.length - 1], p: pts[pts.length - 1], merge: off ? 'off' : 'on', gate: true });
		const e = nodes.length - 1;
		if (off) edge(e, id, 'ramp', `Exit ${number}`, { oneway: true, ramp: 'off', pts: pts.slice().reverse() });
		else edge(id, e, 'ramp', 'Smoketree Freeway ramp', { oneway: true, ramp: 'on', pts });
	}

	// ------------------------------------------------------------ tidy up
	// Only what hangs together stays.
	const legs = nodes.map(() => []);
	for (const e of edges) { legs[e.a].push(e); legs[e.b].push(e); }
	const start = cross(CITY_X[3], 1600), seen = new Set([start]), todo = [start];
	while (todo.length) for (const e of legs[todo.pop()]) for (const n of [e.a, e.b]) if (!seen.has(n)) { seen.add(n); todo.push(n); }
	const map = new Map(), N = nodes.filter((n) => seen.has(n.id)), E = edges.filter((e) => seen.has(e.a));
	N.forEach((n, i) => { map.set(n.id, i); });
	N.forEach((n, i) => { n.id = i; n.legs = []; if (Math.abs(n.raw[0]) >= HALF || Math.abs(n.raw[1]) >= HALF) n.gate = true; });
	E.forEach((e, i) => { e.id = i; e.a = map.get(e.a); e.b = map.get(e.b); N[e.a].legs.push(i); N[e.b].legs.push(i); });
	for (const n of N) {
		const l = n.legs.map((i) => E[i]);
		n.major = l.filter((e) => e.arterial).length > 2;
		// Which openings in a median let people turn in: every other one or so. The rest are right turns only.
		if (l.some((e) => e.set?.median)) n.opening = l.some((e) => e.turns || ['collector', 'industrial'].includes(e.cls)) ? 'left_in' : 'closed';
	}
	return { nodes: N, edges: E, freeway: FREEWAY, parks: [], districtAt, seed };
}

export default {
	id: 'mesaquieta',
	name: 'Mesa Quieta',
	city: 'Mesa Quieta',
	region: 'Southwest',
	about: 'A harbor, a strip of resorts and a highway town in the high desert, with one freeway between them.',
	// It can be played, and is still being worked on: the front page says so.
	early: true,
	seed: 702, half: HALF, pack: 'ca',
	// Plaster, tile, palms and gravel: see docs/maps.md. A build that does not know the style yet makes New England's houses.
	style: 'southwest',
	// Signal poles, cabinets and heads of the kind that is put up in the Southwest.
	// Flashers over the busier crossings that have STOP signs, most of them on a mast arm. See beacons.mjs.
	beacons: { count: 4, arms: 3, first: 'arm', clear: 17 },
	// Crossings in the middle of a block: the wide streets here are far to go around. See midblock.mjs.
	midblock: { signs: 4, rrfb: 8, hybrid: 8 },
	// Lights of their own on some STOP signs: how many, and how many of those have a head over the sign. See stop_lights.mjs.
	stopLights: { count: 8, above: 4 },
	equipment: 'southwest',
	// The few signals from before all the mast arms: on one wire from corner to corner, or on frames at the tops of posts, and what sees the cars at one of them. See `older` in network.mjs.
	older: [['Fifth Street at Paseo Cantera', 'wire'], ['Fairlead Street at Longshore Way', 'wire', 'radar'],
		['Camino Alondra at Seventh Place', 'post'], ['Camino Brisa at Ninth Place', 'post']],
	makePlan, districtAt, landAt, damp, ridge, hill,
	waters: [HARBOR, ...WASHES],
	// The height of the water past the edge of the map, south of the harbor.
	sea: SEA,
	// No shop drives at two places beside the railroad, where the warning signs stand, and no house at the end of the school's
	// court, where the small sweeper turns round.
	// The last ones are room for poles of the high line, where buildings would stand right behind the sidewalk.
	clear: [{ at: [-3504, 2138], r: 7 }, { at: [-736, 802], r: 14 }, { at: add(warp([-767, 4560]), [0, -17]), r: 14 },
		...[[-465, 3711], [-465, 3775], [-465.2, 3840], [-462.5, 3262], [-723.5, 834.8], [-912, 834.8], [-978, 834.8]].map((at) => ({ at, r: 2.5 }))],
	freeway: { path: FREEWAY, half: FWY_HALF, name: 'Smoketree Freeway' },
	rail: { path: RAIL, name: 'Saltpan & Harbor' },
	spurs: [{ path: SPUR, name: 'Wharf spur', cars: [[700, 'flat', 'flat', 'flat', 'flat', 'boxcar'], [1300, 'tank', 'tank', 'hopper', 'hopper'], [2100, 'flat', 'flat', 'flat', 'boxcar', 'boxcar'], [2900, 'hopper', 'hopper', 'flat', 'flat']] }],
	// Hotels on the Mile, by the side of the street they stand on.
	resorts: [
		{ street: 'Candela Mile', near: [2600, 600], name: 'The Gilded Fern', rooms: 24 },
		{ street: 'Candela Mile', near: [2800, 600], name: 'Confetti Row', rooms: 16 },
		{ street: 'Candela Mile', near: [2600, 1400], name: 'The Slow Comet', rooms: 28 },
		{ street: 'Candela Mile', near: [2800, 1400], name: 'Lampwick Hotel', rooms: 12 },
		{ street: 'Candela Mile', near: [2600, 2600], name: 'Velvet Tortoise Resort', rooms: 20 },
		{ street: 'Candela Mile', near: [2800, 3000], name: 'The Second Moon', rooms: 26 },
	],
	footbridges: [{ street: 'Candela Mile', near: [2700, 1880] }, { street: 'Candela Mile', near: [2700, 3480] }],
	trees: 0.003,
	substations: [
		{ id: 'H', name: 'Harbor Substation', near: [-2000, 4300] },
		{ id: 'Y', name: 'Roundhouse Substation', near: [-900, 2800] },
		{ id: 'M', name: 'Molino Substation', near: [-3400, 1900] },
		{ id: 'A', name: 'Acequia Substation', near: [-1700, 300] },
		{ id: 'C', name: 'Candela Substation', near: [2200, 600] },
		{ id: 'R', name: 'Moonrise Substation', near: [3300, 2300] },
		// Hotels take a lot of power: the corridor has five.
		{ id: 'E', name: 'Encore Substation', near: [3200, 1100] },
		{ id: 'K', name: 'Switchback Substation', near: [1850, 1900] },
		{ id: 'L', name: 'Lantern Substation', near: [2350, 3500] },
		{ id: 'F', name: 'Foothill Substation', near: [5000, 1500] },
		{ id: 'B', name: 'Borax Wells Substation', near: [-200, -4300] },
	],
	// The walled neighborhoods, and the shops and offices, have their lines in the ground. The old streets of the highway town keep theirs on poles.
	power: { desert: true, solar: true, high: { kv: 69 }, towers: TOWERS, underground: ['suburb', 'retail', 'office'], overhead: ['Main Street', 'Assay Street', 'Tramway Street', 'Headgate Street', ...MINING.flatMap((n) => [`${n} Street`, `${n} Avenue`])], volts: 7200 },
	// The city's water comes down from the high desert in a main along the Old Grade, which is what `trunk` says: the streets
	// out in the country that have one all the same. It loses its pressure in steps on the way. The big planted streets,
	// which have the most to water, get reclaimed water for it.
	water: {
		hydrants: 'wet', mains: { major: 24, main: 16 }, trunk: ['Old Grade Road', 'State Highway', 'Main Street'],
		zones: [{ name: 'Harbor', upTo: 72 }, { name: 'Mesa', upTo: 108 }, { name: 'Lower Grade', upTo: 140 }, { name: 'Upper Grade', upTo: 175 }, { name: 'High Desert' }],
		reclaimed: ['Candela Mile', 'Moonrise Drive', 'Smoketree Road', 'Foothill Edge Road'],
	},
	climate: { low: 66, high: 101 }, middle: [-1800, 1700],
	rules: { drive: 'right', yellow: 'ite', dark_signal: 'all_way_stop', ped_buffer: 2 },
	// No snow and no metro.
	trades: ['signal', 'fire', 'power', 'water', 'paving', 'sanitation', 'bus', 'road', 'sweep', 'tow', 'radio', 'cell', 'dispatch', 'engine', 'medic', 'police', 'zone', 'parking'],
	agency: {
		state: 'State Highway Department', city: 'City of Mesa Quieta', hospital: 'Tinaja General',
		power: 'Calderita Power', paving: 'Slatewren Paving', tow: 'Burrowgate Towing', cell: 'Palefinch Wireless', fire: 'Emberlatch Life Safety', radio: 'Skywicket Radio Works', bus: 'Tumblewheel Transit',
	},
	// Who is on the radio, and where each works out of. An engine has the number of its station; number 6 is alone in the highway town.
	units: {
		'Unit 12': '', 'Unit 14': '', 'Unit 17': '', 'Unit 21': '', 'Unit 23': '', 'Unit 31': '',
		'Engine 1': 'headquarters', 'Engine 2': 'station_2', 'Engine 3': 'station_3', 'Engine 4': 'station_4', 'Engine 5': 'station_5', 'Engine 6': 'station_6', 'Ladder 2': 'headquarters', 'Ladder 3': 'station_3',
		'Signal 1': 'signals', 'Signal 2': 'signals', 'Line 5': 'power', 'Line 7': 'power', 'Water 1': 'water', 'Water 2': 'water', 'Road 1': 'dpw', 'Road 2': 'dpw', 'Paving 1': 'paving', 'Sanitation 1': 'dpw', 'Sanitation 2': 'dpw', 'Sweeper 1': 'dpw', 'Sweeper 2': 'dpw', 'Parking 1': 'dpw', 'Parking 2': 'dpw',
		'Radio 1': 'headquarters', 'Cell 1': 'cell', 'Cell 2': 'cell', 'Tow 1': 'tow', 'Tow 2': 'tow', 'Safety 1': 'life', 'Safety 2': 'life', 'Medic 1': 'station_4', 'Medic 2': 'hospital', 'Medic 3': 'station_3',
	},
	// Carts in the alleys of the old city, a third one for yard waste, and dumpsters behind the shops.
	trash: { alleys: true, carts: ['trash', 'recycling', 'green'], malls: true },
	yours: { Engine: 'Engine 4', Medic: 'Medic 1', Signal: 'Signal 1' },
	livery: { bus: ['#f3ead6', '#2c6e73', '#d9772b'], police: ['#7a2e1d', '#e0b45a', '#2b2320'], ambulance: ['#d9572b', '#2c6e73'], engine: '#c8641e', works: ['#2c6e73', '#5a2a1c', '#f3ead6', '#d9772b'], works_words: ['CITY OF {CITY}', 'PUBLIC WORKS'], works_seal: 'mesa' },
	signStreets: ['Main St', 'Salina Ave', 'Molino Rd', 'Candela Mile'],
	fuel: { Cinderjack: ['#7a2e1d', '#f2b45a', '#fff1d6'], Palofuego: ['#1f4a57', '#e8a13a', '#f7ecd4'], Drywell: ['#4a3b63', '#d9cfa8', '#f6f1df'] },
	// The ids are the ones the trades look for: see docs/maps.md. `signs` are the words on a building, in its plan's order. The city's own shops are in the old city, and the
	// highway town has a fire station, a fuel station and a store of its own, as it is far from everything else.
	premises: [
		{ id: 'headquarters', plan: 'public_safety', name: 'Public Safety Building', near: [-1900, 1900], districts: CIVIC, number: 200, signs: ['FIRE HEADQUARTERS', 'POLICE', 'PUBLIC SAFETY'] },
		{ id: 'signals', plan: 'base_signals', name: 'City Traffic Signal Shop', near: [-1700, 1200], districts: ANY, number: 75 },
		{ id: 'dpw', plan: 'base_dpw', name: 'Public Works Yard', near: [-1500, 3500], districts: ['industrial', 'urban'], number: 500 },
		{ id: 'power', plan: 'base_power', name: 'Calderita Power Service Center', near: [-1100, 2700], districts: ['industrial', 'urban'], number: 310, signs: ['CALDERITA POWER', 'SERVICE CENTER'] },
		{ id: 'water', plan: 'base_water', name: 'City Water Works', near: [-3300, 700], districts: ANY, number: 88 },
		{ id: 'paving', plan: 'base_paving', name: 'Slatewren Paving', near: [-2000, 4600], districts: ['industrial'], number: 640, signs: ['SLATEWREN', 'PAVING CONTRACTORS'] },
		{ id: 'cell', plan: 'base_cell', name: 'Palefinch Field Office', near: [2400, 3600], districts: ANY, number: 45, signs: ['PALEFINCH', 'FIELD SERVICE'] },
		{ id: 'life', plan: 'life_shop', name: 'Emberlatch Life Safety', near: [-1600, 400], districts: ANY, number: 62, signs: ['TODAY\'S JOBS', 'EMBERLATCH'] },
		{ id: 'bus', plan: 'base_bus', name: 'Tumblewheel Bus Garage', near: [-1700, 3700], districts: ['industrial', 'urban'], number: 820, signs: ['TUMBLEWHEEL TRANSIT', 'BUS GARAGE'] },
		{ id: 'tow', plan: 'base_tow', name: 'Burrowgate Recovery', near: [-3000, 4500], districts: ['industrial', 'urban'], number: 415, signs: ['BURROWGATE', 'TOWING AND RECOVERY'] },
		{ id: 'station_2', plan: 'fire_station', name: 'Fire Station 2', near: [-3700, 2700], districts: ANY, number: 210, apart: 1500, signs: ['STATION 2', 'FIRE DEPARTMENT'] },
		{ id: 'station_3', plan: 'fire_station', name: 'Fire Station 3', near: [3000, 1300], districts: ANY, number: 415, apart: 1500, signs: ['STATION 3', 'FIRE DEPARTMENT'] },
		{ id: 'station_4', plan: 'fire_station', name: 'Fire Station 4', near: [-2900, 700], districts: ANY, number: 128, apart: 1500, signs: ['STATION 4', 'FIRE DEPARTMENT'] },
		{ id: 'station_5', plan: 'fire_station', name: 'Fire Station 5', near: [4600, 3300], districts: ANY, number: 330, apart: 1500, optional: true, signs: ['STATION 5', 'FIRE DEPARTMENT'] },
		{ id: 'station_6', plan: 'fire_station', name: 'Fire Station 6', near: [-600, -4600], districts: TOWNLY, number: 90, apart: 1500, optional: true, signs: ['STATION 6', 'FIRE DEPARTMENT'] },
		{ id: 'office', plan: 'small_office', name: 'Quillstone Associates', near: [-1700, 600], districts: ANY, number: 140 },
		{ id: 'restaurant', plan: 'restaurant', name: 'Copper Ladle Grill', near: [-1900, 1300], districts: ANY, number: 18, signs: ['COPPER LADLE GRILL'] },
		{ id: 'retail', plan: 'retail', name: 'Sandglass Home Goods', near: [-1700, 1100], districts: ANY, number: 900, signs: ['AISLE 1', 'AISLE 1', 'AISLE 2', 'AISLE 2', 'AISLE 3', 'AISLE 3', 'AISLE 4', 'AISLE 4', 'AISLE 5', 'AISLE 5', 'CUSTOMER SERVICE', 'SANDGLASS HOME GOODS'] },
		{ id: 'midrise', plan: 'midrise', name: '200 Candela', near: [-2400, 1900], districts: CIVIC, number: 201, signs: ['200 CANDELA'] },
		{ id: 'hotel', plan: 'hotel', name: 'The Paper Moon Hotel', near: [2900, 1900], districts: ANY, number: 33 },
		{ id: 'apartments', plan: 'apartments', name: 'Veleta House', near: [-3000, 1290], districts: ANY, number: 57, signs: ['VELETA HOUSE'] },
		{ id: 'city_school', plan: 'city_school', name: 'Alondra Street School', near: [-3300, 1900], districts: ANY, number: 121, optional: true, signs: ['WELCOME', 'ALONDRA KESTRELS', 'ALONDRA STREET SCHOOL'] },
		{ id: 'factory', plan: 'factory', name: 'Tidegate Components', near: [-2300, 4700], districts: ['industrial'], number: 700, optional: true, signs: ['TIDEGATE COMPONENTS'] },
		{ id: 'hospital', plan: 'hospital', name: 'Tinaja General', near: [-1600, 2800], districts: ANY, number: 1, optional: true, signs: ['TINAJA GENERAL', 'EMERGENCY'] },
		{ id: 'mall', plan: 'mall', name: 'Moonrise Galleria', near: [4100, 2000], districts: ANY, number: 1000, optional: true, signs: ['MOONRISE GALLERIA', 'LARKSPUR AND SONS', 'FOOD COURT', 'FOOTNOTE SHOES', 'DOG-EAR BOOKS', 'TINPOT TOYS', 'DIALTONE', 'LONG STRIDE', 'THREAD & CO', 'PAPER WREN CARDS', 'HEARTH & HALL', 'MOONRISE PHARMACY', 'PATTY WAGON', 'SLURP', 'SLICE OF LIFE'] },
		{ id: 'school', plan: 'school', name: 'Bajada School', near: [4200, 1400], districts: ANY, number: 400, optional: true, signs: ['TORTOISE CAFE', 'TORTOISES', 'BAJADA SCHOOL'] },
		...STORE_NAMES.map(([name, x, z], k) => ({ id: `store_${k + 1}`, plan: 'corner_store', name, near: [x, z], districts: STORES, number: 12 + k * 47, apart: 900, optional: true })),
		...FUEL_NAMES.map(([name, x, z], k) => ({ id: `fuel_${k + 1}`, plan: 'fuel_station', name, near: [x, z], districts: STORES, number: 305 + k * 90, apart: 1300, optional: true })),
	],
	// Five routes on the big streets, and one for the small buses, where a new driver starts. None goes up to the highway town yet: it is an hour there and back.
	transit: {
		agency: 'Tumblewheel Transit', short: 'TUMBLEWHEEL', garage: 'bus',
		lane: { street: 'Candela Mile', near: [2700, 1600], reach: 700 },
		routes: [
			{ number: '1', name: 'Candela Mile', color: '#d9572b', ends: ['Acequia Road', 'Harborside'], via: [[2700, 0], [2700, 1600], [2700, 4000]] },
			{ number: '3', name: 'Paloverde', color: '#2f6db5', ends: ['Pedernal', 'Smoketree'], via: [[-4480, 2400], [-2040, 2400], [1700, 2400], [4700, 2400]] },
			{ number: '5', name: 'Tejado', color: '#3c8d5a', ends: ['Acequia Road', 'The Docks'], via: [[-2040, 0], [-2040, 1600], [-2040, 4000]] },
			{ number: '8', name: 'Ocotillo', color: '#8a4f9e', ends: ['Pedernal', 'Moonrise'], via: [[-4480, 800], [-1240, 800], [1700, 800], [3700, 800]] },
			{ number: '14', name: 'Harborside', color: '#c2912b', ends: ['Salina', 'Candela Mile'], via: [[-3660, 4000], [-1240, 4000], [2700, 4000]] },
			{ number: '22', name: 'Golondrina', color: '#5b7a2e', bus: 'thirty', ends: ['Acequia Road', 'Yunque'], via: [[-2860, 0], [-2860, 1600], [-1240, 1600]] },
		],
	},
	// One mast in each part of the region, and one in the foothills that sees most of it.
	radio: [
		{ id: 'central', name: 'Central', kind: 'roof', at: [-2450, 2000], height: 32 },
		{ id: 'foothill', name: 'Foothill', kind: 'lattice', at: [-3300, -1800], height: 45 },
		{ id: 'harbor', name: 'Harbor', kind: 'lattice', at: [-150, 4300], height: 45 },
		{ id: 'corridor', name: 'Corridor', kind: 'monopole', at: [3200, 1200], height: 45 },
		{ id: 'southeast', name: 'Southeast', kind: 'lattice', at: [4300, 4900], height: 45 },
		{ id: 'high', name: 'High Desert', kind: 'lattice', at: [-300, -3900], height: 45 },
	],
	cell: {
		small: 30, middle: [-2400, 2000],
		sites: [
			{ id: 'old', name: 'Old City', kind: 'roof', at: [-2300, 1800], height: 30 },
			{ id: 'west', name: 'West Side', kind: 'monopole', at: [-3900, 1500], height: 38 },
			{ id: 'north', name: 'Acequia', kind: 'monopole', at: [-1800, 300], height: 38 },
			{ id: 'dock', name: 'Docks', kind: 'monopole', at: [-3000, 4300], height: 38 },
			{ id: 'exit', name: 'Exit 4', kind: 'monopole', at: [1500, 2500], height: 38 },
			{ id: 'mile', name: 'The Mile', kind: 'monopole', at: [2400, 900], height: 38 },
			{ id: 'edge', name: 'Foothill Edge', kind: 'monopole', at: [5000, 2100], height: 38 },
			{ id: 'grade', name: 'The Grade', kind: 'lattice', at: [-1500, -2300], height: 42 },
			{ id: 'town', name: 'Highway Town', kind: 'lattice', at: [-1100, -5000], height: 42 },
		],
	},
};
