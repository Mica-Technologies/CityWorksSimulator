// What the game reads of a map besides its streets, all of it in map.json: its names, the trades it offers, its weather.
// The build writes it. After a change to these settings alone, this is enough, and takes no time:
//   node tools/world/settings.mjs [map] [--out=folder]
// And after a change to a map that is a download of its own (`apart`), for the list of those in the game:
//   node tools/world/settings.mjs --list
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

/** Every trade there is. A map offers all of them, or those in its own `trades`. */
export const TRADES = ['signal', 'fire', 'power', 'water', 'paving', 'sanitation', 'bus', 'road', 'snow', 'sweep', 'tow', 'radio', 'cell', 'dispatch', 'engine', 'medic', 'police', 'zone', 'parking', 'metro'];
/** What a trade cannot do without, by its name in the map's settings. */
const NEEDS = { radio: 'radio', cell: 'cell', bus: 'transit', metro: 'metro' };
/** The fewest that a trade's lessons and calls work with: they compare one site with its neighbors, and run a train between stations. */
const FEWEST = 3;
/** Units the calls cannot do without: the first word of a unit's name says what it is. The other trades need one of their own. */
const CREWS = { Unit: 2, Engine: 2, Ladder: 1, Signal: 1, Line: 1 };
const CREW_OF = { water: 'Water', road: 'Road', paving: 'Paving', sanitation: 'Sanitation', sweep: 'Sweeper', radio: 'Radio', cell: 'Cell', tow: 'Tow', parking: 'Parking', fire: 'Safety', medic: 'Medic' };
/** Trades that a company with a name of its own does: `agency` has to give it. */
const COMPANIES = ['power', 'paving', 'tow', 'cell', 'fire', 'radio', 'bus', 'metro'];

/** What a map can paint its own way, and how many colors each takes: see Maps.livery. 0 is for words, numbers and names. */
const LIVERY = { bus: 3, police: 3, ambulance: 2, engine: 1, police_clothes: 2, fire_clothes: 2, medic_clothes: 2, medical: 0, fleet: 0, works: 4, works_words: 0, works_seal: 0 };
/** The signal hardware a map can ask for, and the style it is built in. Without `equipment` each signal has its own, by its street. */
export const EQUIPMENT = { southwest: 'west' };

/** The shares a map may give of what stands at its crosswalks: see PushButtons.SHARES and docs/maps.md. */
const CROSSWALKS = { heads: ['bare', 'hood', 'crate'], mounts: ['left', 'right', 'front', 'clamp'], old: ['cast', 'dome', 'flat', 'large', 'drop', 'slab'], middle: ['cast', 'dome', 'flat', 'large', 'drop', 'slab'], new: ['cast', 'dome', 'flat', 'large', 'drop', 'slab'], west: ['cast', 'dome', 'flat', 'large', 'drop', 'slab'] };
function crosswalks(MAP) {
	for (const [k, v] of Object.entries(MAP.crosswalks || {})) {
		if (['rebuilt', 'yellow', 'touchless', 'tops'].includes(k)) {
			if (!(v >= 0 && v <= 100)) throw new Error(`${MAP.id}: crosswalks ${k} is out of a hundred, and not ${v}`);
			continue;
		}
		if (!CROSSWALKS[k]) throw new Error(`${MAP.id}: crosswalks has nothing called ${k}`);
		const odd = Object.keys(v).find((n) => !CROSSWALKS[k].includes(n)), sum = Object.values(v).reduce((a, b) => a + b, 0);
		if (odd) throw new Error(`${MAP.id}: crosswalks ${k} knows no ${odd}`);
		if (!(sum > 0) || Object.values(v).some((n) => !(n >= 0))) throw new Error(`${MAP.id}: the shares of crosswalks ${k} come to nothing`);
	}
}

export function settings(MAP, { seed, chunk, signals }) {
	const trades = (MAP.trades || TRADES).filter((t) => !NEEDS[t] || MAP[NEEDS[t]]), agency = MAP.agency || {};
	const odd = trades.filter((t) => !TRADES.includes(t));
	if (odd.length) throw new Error(`${MAP.id}: there is no trade called ${odd.join(', ')}`);
	if (!trades.includes('signal')) throw new Error(`${MAP.id}: every map has the signal trade`);
	const nameless = COMPANIES.filter((t) => trades.includes(t) && !agency[t]);
	if (nameless.length) throw new Error(`${MAP.id}: agency gives no name for ${nameless.join(', ')}`);
	if (MAP.equipment && !EQUIPMENT[MAP.equipment]) throw new Error(`${MAP.id}: there is no signal equipment called ${MAP.equipment}`);
	const few = (what, l) => { if (l.length < FEWEST) throw new Error(`${MAP.id}: ${what} needs at least ${FEWEST}, and there ${l.length === 1 ? 'is' : 'are'} ${l.length}`); };
	if (trades.includes('radio')) few('radio (sites)', MAP.radio);
	if (trades.includes('cell')) few('cell (sites)', MAP.cell.sites);
	if (trades.includes('bus') && !MAP.transit?.routes.some((r) => r.bus === 'thirty')) throw new Error(`${MAP.id}: one bus route needs bus: 'thirty', for the first trip of a new driver`);
	if (trades.includes('metro')) {
		for (const l of MAP.metro.lines) few(`metro ${l.id} (stations)`, l.stations);
		if (MAP.metro.lines.filter((l) => l.stations.at(-1).yard).length !== 1) throw new Error(`${MAP.id}: metro needs one yard, at the last station of a line`);
	}
	// A map with units of its own lists all of them, each with the building it works out of. Police patrol: ''.
	const { units, bases = {} } = MAP, ids = (MAP.premises || []).map((p) => p.id);
	for (const [part, id] of Object.entries(bases)) if (!ids.includes(id) || ids.includes(part)) throw new Error(`${MAP.id}: bases gives ${part} to ${id}, ${ids.includes(id) ? `and there is a ${part} too` : 'which is no building'}`);
	const yours = {};
	for (const u of Object.values(MAP.yours || {})) if (!units?.[u]) throw new Error(`${MAP.id}: yours names ${u}, which is not in units or has no building`);
	if (units) {
		const of = (word) => Object.keys(units).filter((u) => u.split(' ')[0] === word);
		const least = { ...CREWS, ...Object.fromEntries(trades.filter((t) => CREW_OF[t]).map((t) => [CREW_OF[t], 1])) };
		for (const [word, n] of Object.entries(least)) if (of(word).length < n) throw new Error(`${MAP.id}: units needs ${n} called ${word}`);
		for (const [u, id] of Object.entries(units)) {
			if (!/^[A-Z][a-z]+ \d+$/.test(u)) throw new Error(`${MAP.id}: a unit is a word and a number, and not ${u}`);
			if (id && !ids.includes(bases[id] || id)) throw new Error(`${MAP.id}: ${u} works out of ${id}, which is no building`);
		}
		for (const word of ['Engine', 'Medic', 'Signal']) if (of(word).length) yours[word] = MAP.yours?.[word] || of(word)[0];
		for (const [t, word] of [['engine', 'Engine'], ['medic', 'Medic']]) if (trades.includes(t) && MAP.premises.find((p) => p.id === (bases[units[yours[word]]] || units[yours[word]]))?.plan !== 'fire_station') throw new Error(`${MAP.id}: ${yours[word]} has to work out of a fire station`);
	}
	for (const [k, v] of Object.entries(MAP.livery || {})) {
		const n = LIVERY[k];
		if (n === undefined) throw new Error(`${MAP.id}: there is no livery called ${k}`);
		if (n && ([v].flat().length !== n || [v].flat().some((c) => !/^#[0-9a-f]{6}$/i.test(c)))) throw new Error(`${MAP.id}: the livery ${k} takes ${n} color${n > 1 ? 's' : ''} such as #15306b`);
	}
	crosswalks(MAP);
	const unknown = [...Object.keys(MAP.trash || {}).filter((k) => !['alleys', 'carts', 'malls'].includes(k)), ...(MAP.trash?.carts || []).filter((k) => !['trash', 'recycling', 'green'].includes(k))];
	if (unknown.length) throw new Error(`${MAP.id}: trash knows no ${unknown.join(', ')}`);
	const signs = Object.fromEntries((MAP.premises || []).filter((p) => p.signs).map((p) => [p.id, p.signs]));
	return {
		format: 1, id: MAP.id, name: MAP.name, city: MAP.city || MAP.name, region: MAP.region, about: MAP.about, seed, half: MAP.half, chunk, signals, trades,
		voice: MAP.voice ?? MAP.id, middle: MAP.middle || [0, 0], climate: MAP.climate || { low: 58, high: 84 }, style: MAP.style, crosswalks: MAP.crosswalks, rules: MAP.rules, agency, signs, streets: MAP.signStreets || [], fuel: MAP.fuel || {}, freeway: MAP.freeway?.name || '', metro: MAP.metro?.texts || {},
		...(units ? { units, yours } : {}), ...(MAP.bases ? { bases } : {}), ...(MAP.livery ? { livery: MAP.livery } : {}),
		...(MAP.equipment && { equipment: MAP.equipment }),
		...(MAP.playable === false && { playable: false }), ...(MAP.early && { early: true }), ...(MAP.apart && { apart: true }),
		...(MAP.trash && { trash: MAP.trash }),
		// Only where a map gives them: how its power and its water are laid.
		power: MAP.power, water: MAP.water,
	};
}

/** The maps that are a download of their own, for the game to name when they are not there: game/data/maps.json. */
export const LIST = path.join(import.meta.dirname, '../../game/data/maps.json');
export async function apart() {
	const out = [];
	for (const f of fs.readdirSync(path.join(import.meta.dirname, 'maps')).sort()) {
		const MAP = (await import(`./maps/${f}`)).default;
		// One that is not ready is not offered, and no release packs it.
		if (MAP?.apart && MAP.playable !== false) out.push({ id: MAP.id, name: MAP.name, region: MAP.region, about: MAP.about, ...(MAP.early && { early: true }) });
	}
	return JSON.stringify(out, null, '\t') + '\n';
}

/** Those that come with the game. The small ones that only a test builds are no part of it. */
export async function inGame() {
	const out = [];
	for (const f of fs.readdirSync(path.join(import.meta.dirname, 'maps')).sort()) {
		const MAP = (await import(`./maps/${f}`)).default;
		if (MAP?.id && !MAP.id.startsWith('test') && !MAP.apart && MAP.playable !== false) out.push(MAP.id);
	}
	return out;
}

export const writeSettings = (dir, MAP, built) => fs.writeFileSync(path.join(dir, 'map.json'), JSON.stringify(settings(MAP, built), null, '\t'));

/** Where a map is built: beside the others, or in the folder that `--out=` names. The build empties it first, so it has to be a map's. */
export function outOf(id) {
	const own = process.argv.find((a) => a.startsWith('--out='))?.slice(6), dir = path.resolve(own || path.join(import.meta.dirname, '../../game/maps', id));
	if (own && fs.existsSync(dir) && fs.readdirSync(dir).length && !fs.existsSync(path.join(dir, 'map.json'))) throw new Error(`${dir} holds something else than a map`);
	return dir;
}

if (process.argv[1] === fileURLToPath(import.meta.url) && process.argv.includes('--list')) {
	fs.writeFileSync(LIST, await apart());
	console.log(`${LIST} written`);
} else if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const id = process.argv.slice(2).find((a) => !a.startsWith('--')) || 'merrimack', dir = outOf(id);
	const was = JSON.parse(fs.readFileSync(path.join(dir, 'map.json'), 'utf8'));
	writeSettings(dir, (await import(`./maps/${id}.mjs`)).default, was);
	console.log(`${path.join(dir, 'map.json')} written`);
}
