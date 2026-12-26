// The small flat town of the tests again, with its power and its water laid the way a hot, dry city does it: buried lines
// with green cabinets in the newer streets, and hydrants that stand full of water. Only for the tests:
//   node tools/world/build.mjs testdry --out=.tmp/dry/testdry
import flat from './testflat.mjs';

export default {
	...flat,
	id: 'testdry', name: 'Tarrowby Dry', about: 'The same level blocks, with buried lines and wet hydrants.',
	power: { underground: ['suburb'], overhead: ['Marker Street', 'Third Avenue'], volts: 7200 },
	water: { hydrants: 'wet' },
};
