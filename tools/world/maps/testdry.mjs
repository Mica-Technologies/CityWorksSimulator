// The small town of the tests again, with its power and its water laid the way a hot, dry city does it: buried lines with
// green cabinets in the newer streets, hydrants that stand full of water, and a lower and an upper town with a slope
// between them, so that the water needs two pressure zones. Only for the tests:
//   node tools/world/build.mjs testdry --out=.tmp/dry/testdry
import flat from './testflat.mjs';
import { smooth } from '../util.mjs';

export default {
	...flat,
	id: 'testdry', name: 'Tarrowby Dry', about: 'The same blocks in a lower and an upper town, with buried lines and wet hydrants.',
	// A fire station and radio sites, so that the test of playing together can go through everything it asks for.
	trades: [...flat.trades, 'radio'],
	agency: { ...flat.agency, radio: 'Tarrowby Radio Shop' },
	units: { ...flat.units, 'Radio 2': 'headquarters' },
	premises: [...flat.premises, { id: 'station_1', plan: 'fire_station', name: 'Tarrowby Fire Station 1', near: [600, -200], districts: ['suburb'], number: 70 }],
	radio: [
		{ id: 'central', name: 'Central', kind: 'monopole', at: [150, 700], height: 45 },
		{ id: 'northwest', name: 'Northwest', kind: 'lattice', at: [-850, -700], height: 45 },
		{ id: 'northeast', name: 'Northeast', kind: 'monopole', at: [850, -700], height: 45 },
		{ id: 'southwest', name: 'Southwest', kind: 'lattice', at: [-850, 700], height: 45 },
		{ id: 'southeast', name: 'Southeast', kind: 'lattice', at: [850, 700], height: 45 },
	],
	power: { underground: ['suburb', 'industrial'], high: { kv: 69 }, overhead: ['Marker Street', 'Third Avenue'], volts: 7200, desert: true },
	hill: (x) => 60 + 30 * smooth(0, 400, x),
	substations: { apart: 1300, names: ['Kiln Substation', 'Orchard Substation', 'Quarry Substation', 'Ferry Substation'] },
	water: { hydrants: 'wet', mains: { major: 24, main: 20, minor: 16 }, zones: [{ name: 'Lower', upTo: 70 }, { name: 'Upper' }], reclaimed: ['Harrow Street', 'Level Avenue', 'Seventh Avenue'] },
};
