// The small town of the tests again, with its power and its water laid the way a hot, dry city does it: buried lines with
// green cabinets in the newer streets, hydrants that stand full of water, and a lower and an upper town with a slope
// between them, so that the water needs two pressure zones. Only for the tests:
//   node tools/world/build.mjs testdry --out=.tmp/dry/testdry
import flat from './testflat.mjs';
import { smooth } from '../util.mjs';

export default {
	...flat,
	id: 'testdry', name: 'Tarrowby Dry', about: 'The same blocks in a lower and an upper town, with buried lines and wet hydrants.',
	// Radio sites, so that the test of playing together can go through everything it asks for. Without the tow yard and the two
	// buildings of the fire alarm trade: they stand on the lots that the substations need, and with only one of those
	// the high line has no steel poles.
	trades: [...flat.trades.filter((t) => !['fire', 'tow'].includes(t)), 'radio'],
	premises: flat.premises.filter((p) => !['tow', 'life', 'office'].includes(p.id)),
	agency: { ...flat.agency, radio: 'Tarrowby Radio Shop' },
	units: { ...Object.fromEntries(Object.entries(flat.units).filter(([, home]) => !['tow', 'life'].includes(home))), 'Radio 2': 'headquarters' },
	radio: [
		{ id: 'central', name: 'Central', kind: 'monopole', at: [150, 700], height: 45 },
		{ id: 'northwest', name: 'Northwest', kind: 'lattice', at: [-850, -700], height: 45 },
		{ id: 'northeast', name: 'Northeast', kind: 'monopole', at: [850, -700], height: 45 },
		{ id: 'southwest', name: 'Southwest', kind: 'lattice', at: [-850, 700], height: 45 },
		{ id: 'southeast', name: 'Southeast', kind: 'lattice', at: [850, 700], height: 45 },
	],
	power: { underground: ['suburb', 'industrial'], high: { kv: 69 }, overhead: ['Marker Street', 'Third Avenue'], volts: 7200, desert: true,
		// A big line down the empty edge of the town.
		towers: { paths: { edge: [[-945, -985], [-945, 985]] }, lines: [{ path: 'edge', off: 0, span: 240, kinds: ['waist'], turn: 'waist_stop', w: 0.017, twin: 0.42 }] } },
	hill: (x) => 60 + 30 * smooth(0, 400, x),
	substations: { apart: 1300, names: ['Kiln Substation', 'Orchard Substation', 'Quarry Substation', 'Ferry Substation'] },
	water: { hydrants: 'wet', mains: { major: 24, main: 20, minor: 16 }, zones: [{ name: 'Lower', upTo: 70 }, { name: 'Upper' }], reclaimed: ['Harrow Street', 'Level Avenue', 'Seventh Avenue'] },
};
