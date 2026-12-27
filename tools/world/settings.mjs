// What the game reads of a map besides its streets, all of it in map.json: its names, the trades it offers, its weather.
// The build writes it. After a change to these settings alone, this is enough, and takes no time:
//   node tools/world/settings.mjs [map] [--out=folder]
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

/** Every trade there is. A map offers all of them, or those in its own `trades`. */
export const TRADES = ['signal', 'fire', 'power', 'water', 'paving', 'sanitation', 'bus', 'road', 'snow', 'tow', 'radio', 'cell', 'dispatch', 'engine', 'medic', 'police', 'zone', 'metro'];
/** What a trade cannot do without, by its name in the map's settings. */
const NEEDS = { radio: 'radio', cell: 'cell', bus: 'transit', metro: 'metro' };
/** Trades that a company with a name of its own does: `agency` has to give it. */
const COMPANIES = ['power', 'paving', 'tow', 'cell', 'fire', 'radio', 'bus', 'metro'];

/** The signal hardware a map can ask for, and the style it is built in. Without `equipment` each signal has its own, by its street. */
export const EQUIPMENT = { southwest: 'west' };

export function settings(MAP, { seed, chunk, signals }) {
	const trades = (MAP.trades || TRADES).filter((t) => !NEEDS[t] || MAP[NEEDS[t]]), agency = MAP.agency || {};
	const odd = trades.filter((t) => !TRADES.includes(t));
	if (odd.length) throw new Error(`${MAP.id}: there is no trade called ${odd.join(', ')}`);
	if (!trades.includes('signal')) throw new Error(`${MAP.id}: every map has the signal trade`);
	const nameless = COMPANIES.filter((t) => trades.includes(t) && !agency[t]);
	if (nameless.length) throw new Error(`${MAP.id}: agency gives no name for ${nameless.join(', ')}`);
	if (MAP.equipment && !EQUIPMENT[MAP.equipment]) throw new Error(`${MAP.id}: there is no signal equipment called ${MAP.equipment}`);
	const signs = Object.fromEntries((MAP.premises || []).filter((p) => p.signs).map((p) => [p.id, p.signs]));
	return {
		format: 1, id: MAP.id, name: MAP.name, city: MAP.city || MAP.name, region: MAP.region, about: MAP.about, seed, half: MAP.half, chunk, signals, trades,
		voice: MAP.voice ?? MAP.id, middle: MAP.middle || [0, 0], climate: MAP.climate || { low: 58, high: 84 }, rules: MAP.rules, agency, signs, streets: MAP.signStreets || [], fuel: MAP.fuel || {}, freeway: MAP.freeway?.name || '',
		...(MAP.equipment && { equipment: MAP.equipment }),
		...(MAP.playable === false && { playable: false }),
		// Only where a map gives them: how its power and its water are laid.
		power: MAP.power, water: MAP.water,
	};
}

export const writeSettings = (dir, MAP, built) => fs.writeFileSync(path.join(dir, 'map.json'), JSON.stringify(settings(MAP, built), null, '\t'));

/** Where a map is built: beside the others, or in the folder that `--out=` names. The build empties it first, so it has to be a map's. */
export function outOf(id) {
	const own = process.argv.find((a) => a.startsWith('--out='))?.slice(6), dir = path.resolve(own || path.join(import.meta.dirname, '../../game/maps', id));
	if (own && fs.existsSync(dir) && fs.readdirSync(dir).length && !fs.existsSync(path.join(dir, 'map.json'))) throw new Error(`${dir} holds something else than a map`);
	return dir;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const id = process.argv.slice(2).find((a) => !a.startsWith('--')) || 'merrimack', dir = outOf(id);
	const was = JSON.parse(fs.readFileSync(path.join(dir, 'map.json'), 'utf8'));
	writeSettings(dir, (await import(`./maps/${id}.mjs`)).default, was);
	console.log(`${path.join(dir, 'map.json')} written`);
}
