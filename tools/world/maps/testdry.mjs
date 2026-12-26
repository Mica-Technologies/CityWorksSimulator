// The small town of the tests again, with its power and its water laid the way a hot, dry city does it: buried lines with
// green cabinets in the newer streets, hydrants that stand full of water, and a lower and an upper town with a slope
// between them, so that the water needs two pressure zones. Only for the tests:
//   node tools/world/build.mjs testdry --out=.tmp/dry/testdry
import flat from './testflat.mjs';
import { smooth } from '../util.mjs';

export default {
	...flat,
	id: 'testdry', name: 'Tarrowby Dry', about: 'The same blocks in a lower and an upper town, with buried lines and wet hydrants.',
	power: { underground: ['suburb'], overhead: ['Marker Street', 'Third Avenue'], volts: 7200, desert: true },
	hill: (x) => 60 + 30 * smooth(0, 400, x),
	water: { hydrants: 'wet', zones: [{ name: 'Lower', upTo: 70 }, { name: 'Upper' }], reclaimed: ['Harrow Street', 'Level Avenue', 'Seventh Avenue'] },
};
