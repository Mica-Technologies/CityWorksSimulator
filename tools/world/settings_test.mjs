// What a map's settings may not say: the build has to stop, with words that say why.
//   node tools/world/settings_test.mjs
import fs from 'node:fs';
import { apart, LIST, settings } from './settings.mjs';
import { changes, format } from './shape.mjs';
import first from './maps/merrimack.mjs';
import town from './maps/testflat.mjs';

const built = { seed: 1, chunk: 100, signals: 9 };
let bad = 0, n = 0;
const ok = (c, what) => { n++; if (!c) { bad++; console.log(`FAIL ${what}`); } };
const refused = (MAP, why, what) => {
	let said = '';
	try { settings(MAP, built); } catch (e) { said = e.message; }
	ok(why.test(said), `${what}: ${said || 'taken'}`);
};
const line = (id, count, yard) => ({ id, stations: Array.from({ length: count }, (_, i) => ({ id: `${id}${i}`, yard: yard && i === count - 1 })) });
const units = (more, less = []) => ({ ...town, units: { ...Object.fromEntries(Object.entries(town.units).filter(([u]) => !less.includes(u))), ...more } });

const a = settings(first, built), b = settings(town, built);
ok(!('units' in a) && !('bases' in a) && !('livery' in a), 'the first map has the units, buildings and colors the game knows by itself');
ok(b.yours.Engine === 'Engine 71' && b.yours.Signal === 'Signal 1' && !('Medic' in b.yours), 'the first of each kind is the player\'s');
ok(settings({ ...town, yours: { Signal: 'Signal 8' } }, built).yours.Signal === 'Signal 8', 'unless the map says which');
for (const [t, more] of [['radio', (l) => ({ radio: l })], ['cell', (l) => ({ cell: { sites: l } })]]) {
	const map = (count) => ({ ...town, trades: ['signal', t], agency: { ...town.agency, [t]: 'Made-Up Radio' }, units: { ...town.units, 'Radio 1': 'headquarters', 'Cell 1': 'headquarters' }, ...more(Array.from({ length: count }, () => ({}))) });
	refused(map(2), /at least 3, and there are 2/, `${t} with two sites`);
	ok(settings(map(3), built).trades.includes(t), `${t} with three`);
}
const metro = (...lines) => ({ ...town, trades: ['signal', 'metro'], agency: { ...town.agency, metro: 'Made-Up Metro' }, metro: { lines } });
refused(metro(line('a', 2, true)), /at least 3/, 'a line with two stations');
refused(metro(line('a', 4, false)), /one yard/, 'no yard');
refused(metro(line('a', 4, true), line('b', 4, true)), /one yard/, 'two yards');
ok(settings(metro(line('a', 3, true)), built).trades.includes('metro'), 'one line with three stations');
ok(!settings({ ...town, trades: ['signal', 'metro'] }, built).trades.includes('metro'), 'no metro, no trade');
const bus = (kind) => ({ ...town, trades: ['signal', 'bus'], agency: { ...town.agency, bus: 'Made-Up Transit' }, transit: { routes: [{ number: '7', bus: kind }] } });
refused(bus('forty'), /bus: 'thirty'/, 'no route for a new driver');
ok(settings(bus('thirty'), built).trades.includes('bus'), 'a route for the small bus');
refused(units({}, ['Line 40']), /1 called Line/, 'nobody for the wires');
refused(units({}, ['Tow 9']), /1 called Tow/, 'a towing trade with no truck');
refused(units({ 'Engine 72': 'nowhere' }), /which is no building/, 'an engine from nowhere');
refused(units({ 'Big Engine': 'firehouse' }), /a word and a number/, 'a unit with no number');
refused({ ...town, crosswalks: { old: { bell: 1 } } }, /knows no bell/, 'a push button of no kind');
refused({ ...town, crosswalks: { rebuilt: 140 } }, /out of a hundred/, 'more corners rebuilt than there are');
refused({ ...town, crosswalks: { heads: { bare: 0 } } }, /come to nothing/, 'no pedestrian heads to choose from');
refused({ ...town, crosswalks: { lamps: {} } }, /nothing called lamps/, 'a setting for crosswalks that is none');
ok(settings({ ...town, crosswalks: { heads: { hood: 3, bare: 1 }, rebuilt: 25 } }, built).crosswalks.rebuilt === 25 && !settings(town, built).crosswalks, 'its own shares, and none where none are given');
refused({ ...town, yours: { Engine: 'Engine 1' } }, /not in units/, 'an engine for the player that is not there');
refused({ ...town, yours: { Engine: 'Engine 70' }, units: { ...town.units, 'Engine 70': 'office' } }, /fire station/, 'an engine out of an office');
refused({ ...town, bases: { dpw: 'nowhere' } }, /no building/, 'a part for no building');
refused({ ...town, bases: { ...town.bases, power: 'street_yard' } }, /a power too/, 'a part that has a building already');
refused({ ...town, livery: { police: ['#112233'] } }, /takes 3 colors/, 'one color for three');
ok(settings({ ...town, livery: { works: ['#112233', '#112233', '#112233', '#112233'], works_words: ['TOWN OF {CITY}', 'STREETS'], works_seal: 'mesa' } }, built).livery.works_seal === 'mesa', 'the paint of the city\'s own trucks');
refused({ ...town, livery: { works: ['#112233'] } }, /takes 4 colors/, 'one color for the city\'s trucks');
refused({ ...town, livery: { trains: '#112233' } }, /no livery called/, 'a livery nobody wears');
ok(settings({ ...town, apart: true }, built).apart && !('apart' in b), 'a map that is a download of its own says so');
ok(!first.apart, 'the first map always comes with the game');
ok(fs.readFileSync(LIST, 'utf8').replaceAll('\r', '') === await apart(), 'the game knows which maps are a download of their own: run node tools/world/settings.mjs --list');
ok(format() === b.format, 'the game and the build agree on the format of a map');
ok(!changes(['a: number', 'b: list'], ['a: number', 'b: list']).length, 'the same fields are no change');
ok(changes(['a: number', 'b: list'], ['a: string', 'c: list']).length === 4, 'a field that is gone, one that is new and one of another kind are');
console.log(`map settings: ${n} checks, ${bad} failed`);
process.exit(bad ? 1 : 0);
