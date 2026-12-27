// A small dry town that shows every kind of land the style `southwest` can fill, on the streets of testflat. For looking at
// and for the tests: like testflat it is built outside game/maps, so that it is in no release.
//   node tools/world/build.mjs testlook --out=.tmp/maps/testlook
import flat from './testflat.mjs';
import { noise, smooth } from '../util.mjs';

const row = (z, list) => list[Math.max(0, list.findIndex(([to]) => z < to))][1];
/** What stands there, from west to east in four strips. */
const landAt = ([x, z]) => {
	if (Math.max(Math.abs(x), Math.abs(z)) > 815) return 'rural';
	if (x < -410) return row(z, [[-390, 'highway'], [210, 'urban'], [900, 'port']]);
	if (x < -10) return row(z, [[-390, 'suburb'], [390, 'downtown'], [900, 'office']]);
	if (x < 390) return row(z, [[-390, 'suburb'], [-190, 'retail'], [900, 'resort']]);
	return row(z, [[190, 'suburb'], [610, 'retail'], [900, 'industrial']]);
};
/** The same in the words the game knows. */
const KNOWN = { highway: 'urban', port: 'industrial', resort: 'retail' };
const districtAt = (p) => { const l = landAt(p); return KNOWN[l] || l; };
const hill = (x, z) => 62 + x * 0.003 - z * 0.004 + (noise(x / 500, z / 500, 5) - 0.5) * 3;

export default {
	...flat,
	id: 'testlook', name: 'Sorrel Wells', city: 'Sorrel Wells', region: 'the test bench', about: 'One of everything a desert map can have.',
	seed: 11, style: 'southwest', districtAt, landAt, hill, makePlan: (seed) => ({ ...flat.makePlan(seed), districtAt }),
	/** An irrigation ditch along the north edge. */
	damp: ([x, z]) => 1 - smooth(6, 26, Math.abs(z + 900 + Math.sin(x / 90) * 14)),
	climate: { low: 74, high: 107 },
};
