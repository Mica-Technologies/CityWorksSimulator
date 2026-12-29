// A small flat town for the tests alone: a few blocks, with names of its own and without some of the trades. It shows that
// the game takes such things from the map. tools/test.mjs builds it outside game/maps, so it is never in a release:
//   node tools/world/build.mjs testflat --out=.tmp/maps/testflat
import { Path } from '../util.mjs';

const HALF = 1000;
const NS = [[-800, 'local', 'Tansy Street'], [-400, 'collector', 'Harrow Street'], [0, 'main', 'Marker Street'], [400, 'minor', 'Oxbow Street'], [800, 'local', 'Pellam Street']];
const EW = [[-800, 'local', 'First Avenue'], [-600, 'local', 'Second Avenue'], [-400, 'minor', 'Third Avenue'], [-200, 'local', 'Fourth Avenue'], [0, 'major', 'Level Avenue'], [200, 'local', 'Sixth Avenue'], [400, 'minor', 'Seventh Avenue'], [600, 'local', 'Eighth Avenue'], [800, 'local', 'Ninth Avenue']];

const districtAt = ([x, z]) => (Math.max(Math.abs(x), Math.abs(z)) > 900 ? 'rural' : Math.abs(x) < 390 && Math.abs(z) < 390 ? 'downtown' : z > 390 ? 'industrial' : x < 0 ? 'urban' : 'suburb');

function makePlan(seed) {
	const nodes = [], edges = [];
	const node = (p, extra = {}) => { nodes.push({ id: nodes.length, p, legs: [], ...extra }); return nodes.length - 1; };
	const edge = (a, b, cls, name) => {
		const e = { id: edges.length, a, b, cls, name, pts: [nodes[a].p, nodes[b].p] };
		const p = new Path(e.pts);
		e.pts = p.stations(0, p.length, 14).map((s) => p.at(s));
		edges.push(e);
		nodes[a].legs.push(e.id);
		nodes[b].legs.push(e.id);
	};
	const grid = NS.map(([x, u]) => EW.map(([z, v]) => node([x, z], { major: u !== 'local' && v !== 'local' })));
	// The larger streets go on out of town. The others end at the last one they meet.
	NS.forEach(([x, cls, name], i) => {
		for (let j = 0; j + 1 < EW.length; j++) edge(grid[i][j], grid[i][j + 1], cls, name);
		if (cls !== 'local') { edge(node([x, -HALF], { gate: true }), grid[i][0], cls, name); edge(grid[i].at(-1), node([x, HALF], { gate: true }), cls, name); }
	});
	EW.forEach(([z, cls, name], j) => {
		for (let i = 0; i + 1 < NS.length; i++) edge(grid[i][j], grid[i + 1][j], cls, name);
		if (cls !== 'local') { edge(node([-HALF, z], { gate: true }), grid[0][j], cls, name); edge(grid.at(-1)[j], node([HALF, z], { gate: true }), cls, name); }
	});
	return { nodes, edges, freeway: [], parks: [], districtAt, seed };
}

export default {
	id: 'testflat', name: 'Tarrowby Flats', city: 'Tarrowby', region: 'the test bench', about: 'A few level blocks for the tests.',
	seed: 7, half: HALF, makePlan, districtAt, hill: () => 60,
	trades: ['signal', 'fire', 'power', 'water', 'road', 'tow', 'zone', 'dispatch', 'engine', 'police'],
	// No recorded street names: the dispatcher's own words are all there is.
	voice: '',
	middle: [400, 0], climate: { low: 75, high: 108 },
	// A school zone without its school.
	zones: [{ id: 'zone', name: 'Tarrowby Primary', street: 'Third Avenue', near: [-600, -400], long: 60 }],
	premises: [
		{ id: 'headquarters', plan: 'public_safety', name: 'Tarrowby Public Safety', near: [-200, 200], districts: ['urban', 'downtown', 'industrial', 'suburb'], number: 10 },
		{ id: 'signals', plan: 'base_signals', name: 'Tarrowby Signal Shop', near: [200, 400], districts: ['urban', 'downtown', 'industrial', 'suburb'], number: 20 },
		{ id: 'street_yard', plan: 'base_dpw', name: 'Tarrowby Street Yard', near: [-600, 600], districts: ['urban', 'industrial', 'suburb'], number: 30 },
		{ id: 'power', plan: 'base_power', name: 'Skerrin Electric Yard', near: [600, 600], districts: ['urban', 'industrial', 'suburb'], number: 40, signs: ['SKERRIN ELECTRIC', 'LINE CREWS'] },
		{ id: 'water', plan: 'base_water', name: 'Tarrowby Water', near: [-600, -400], districts: ['urban', 'industrial', 'suburb'], number: 50 },
		{ id: 'tow', plan: 'base_tow', name: 'Quennelby Towing', near: [-600, 400], districts: ['urban', 'industrial', 'suburb'], number: 70, signs: ['QUENNELBY', 'TOWING'] },
		{ id: 'life', plan: 'life_shop', name: 'Ampleforge Life Safety', near: [200, -600], districts: ['urban', 'downtown', 'industrial', 'suburb'], number: 80 },
		{ id: 'firehouse', plan: 'fire_station', name: 'Tarrowby Fire Station 7', near: [600, 0], districts: ['urban', 'downtown', 'industrial', 'suburb'], number: 90 },
		{ id: 'office', plan: 'small_office', name: 'Pettibrook Associates', near: [-200, -200], districts: ['urban', 'downtown', 'industrial', 'suburb'], number: 100 },
		{ id: 'fuel_1', plan: 'fuel_station', name: 'Wicklebrook Fuel', near: [600, -400], districts: ['urban', 'industrial', 'suburb', 'downtown'], number: 60, optional: true },
	],
	// The public works yard has another id than the game knows it by.
	bases: { dpw: 'street_yard' },
	units: {
		'Unit 3': '', 'Unit 5': '', 'Engine 71': 'firehouse', 'Engine 70': 'headquarters', 'Ladder 7': 'firehouse', 'Signal 1': 'signals', 'Signal 8': 'signals', 'Line 40': 'power',
		'Water 3': 'water', 'Road 6': 'dpw', 'Tow 9': 'tow', 'Safety 4': 'life',
	},
	livery: { bus: ['#e8e0d0', '#7a2f1d', '#e0b040'], fleet: { forty: 310, thirty: 95 }, police: ['#1f4d2b', '#d0d0c8', '#1f4d2b'], ambulance: ['#7a2f1d', '#e0b040'], engine: '#b88a12', medical: 'TARROWBY MEDICAL', police_clothes: ['#5a5038', '#3a3428'], fire_clothes: ['#20242a', '#20242a'], medic_clothes: ['#7a2f1d', '#2a2a2a'], works: ['#2f6f73', '#3a2a1a', '#f0e6cc', '#b5562e'], works_words: ['TOWN OF {CITY}', 'STREETS'], works_seal: 'mesa' },
	substations: [{ id: 'T', name: 'Skerrin Substation', near: [600, 700] }],
	rules: { drive: 'right', yellow: 'ite', dark_signal: 'all_way_stop', ped_buffer: 2 },
	agency: { state: 'State Roads', city: 'Tarrowby Traffic', hospital: 'Tarrowby Clinic', power: 'Skerrin Electric', tow: 'Quennelby Towing', fire: 'Ampleforge Life Safety' },
	signStreets: ['Marker St', 'Oxbow St', 'Level Ave', 'Harrow St'],
	fuel: { Wicklebrook: ['#6b3f1d', '#d9c08a', '#fff4dc'] },
};
