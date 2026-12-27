// What a built map looks like to the game: its files, and which fields and kinds of value each holds. A map that is a
// download of its own stays on a player's computer when the game is upgraded, so a change here needs somebody to decide
// whether the maps players have still work. The answer is kept in shape.json, and the `map-shape` test fails until there is one.
//   node tools/world/shape.mjs [folder]...                    compares built maps with it
//   node tools/world/shape.mjs [folder]... --old-maps-play="why"   writes it: older maps still work with this game
//   node tools/world/shape.mjs [folder]... --new-format       writes it, after FORMAT went up in maps.gd and settings.mjs
// Without a folder it takes .tmp/maps/testflat and game/maps/merrimack, which have to be freshly built.
// It cannot see a number that has come to mean something else, or bytes that are packed in another way: raise FORMAT for those.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const root = path.resolve(import.meta.dirname, '../..'), LIST = path.join(import.meta.dirname, 'shape.json');
// What is named by a number or a square is one kind of thing, however many there are.
const named = (k) => (/^-?\d+([_>,-]-?\d+)*$/.test(k) ? '*' : k);
// Tables whose keys are chosen by the plan of the map, and are no fields.
const TABLES = /^(map\.json\.(agency|bases|signs|units|yours|fuel)|world\.json\.far)$/;

/** Every field in a built map as "where: kinds", in order. */
export function shape(dir) {
	const seen = new Map(), add = (at, kind) => seen.set(at, (seen.get(at) || new Set()).add(kind));
	const walk = (v, at) => {
		if (Array.isArray(v)) { add(at, 'list'); for (const x of v) walk(x, `${at}[]`); }
		else if (v && typeof v === 'object') { add(at, 'table'); for (const k in v) walk(v[k], `${at}.${TABLES.test(at) ? '*' : named(k)}`); }
		else add(at, v === null ? 'nothing' : typeof v);
	};
	const head = (b) => { const raw = zlib.inflateSync(b.subarray(4)); return JSON.parse(raw.subarray(8, 8 + raw.readUInt32LE(0))); };
	for (const f of fs.readdirSync(dir, { recursive: true }).map((q) => q.split(path.sep).join('/'))) {
		const file = path.join(dir, f), at = f.replace(/\d+/g, '#');
		if (path.posix.basename(f).startsWith('.') || !fs.statSync(file).isFile()) continue;
		const b = fs.readFileSync(file);
		if (f.endsWith('.json')) walk(JSON.parse(b), at);
		else if (f === 'regions.bin') for (const [off, size] of Object.values(JSON.parse(fs.readFileSync(path.join(dir, 'world.json'))).regions.at)) walk(head(b.subarray(off, off + size)), at);
		else if (f.endsWith('.bin')) walk(head(b), at);
		else add(at, 'file');
	}
	return [...seen].map(([at, kinds]) => `${at}: ${[...kinds].sort().join(' or ')}`).sort();
}

/** What is wrong between the list and a map, as lines to print. */
export function changes(was, is) {
	const a = new Set(was), b = new Set(is);
	return [...was.filter((l) => !b.has(l)).map((l) => `  gone  ${l}`), ...is.filter((l) => !a.has(l)).map((l) => `  new   ${l}`)];
}

/** The number in maps.gd, and the one that settings.mjs writes. They have to be the same. */
export function format() {
	const of = (f, re) => Number(re.exec(fs.readFileSync(path.join(root, f), 'utf8'))?.[1]);
	const game = of('game/scripts/core/maps.gd', /^const FORMAT := (\d+)/m), tools = of('tools/world/settings.mjs', /^\t\tformat: (\d+), id: MAP\.id/m);
	if (!game || game !== tools) throw new Error(`FORMAT is ${game} in maps.gd, and settings.mjs writes ${tools}`);
	return game;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const args = process.argv.slice(2), why = args.find((a) => a.startsWith('--old-maps-play='))?.slice(16).trim(), raised = args.includes('--new-format');
	const given = args.filter((a) => !a.startsWith('--')), odd = args.find((a) => a.startsWith('--') && a !== '--new-format' && !a.startsWith('--old-maps-play='));
	if (odd || (why !== undefined && (!why || raised))) { console.error('Say --old-maps-play="why they still work", or --new-format'); process.exit(1); }
	const dirs = (given.length ? given : ['.tmp/maps/testflat', 'game/maps/merrimack'].map((d) => path.join(root, d))), list = JSON.parse(fs.readFileSync(LIST, 'utf8')), now = format();
	if (raised && now <= list.format) { console.error(`FORMAT is still ${now}. Raise it in game/scripts/core/maps.gd and tools/world/settings.mjs, and build the maps again.`); process.exit(1); }
	if (why && now !== list.format) { console.error(`FORMAT went from ${list.format} to ${now}, so older maps do not work. Use --new-format.`); process.exit(1); }
	let bad = 0;
	for (const dir of dirs) {
		const { id, format: made } = JSON.parse(fs.readFileSync(path.join(dir, 'map.json'), 'utf8')), is = shape(dir), diff = changes(list.maps[id] || [], is);
		if (made !== now) { console.error(`${id} was built with format ${made}, and FORMAT is ${now}: build it again.`); process.exit(1); }
		if (why || raised) { list.maps[id] = is; continue; }
		console.log(`${id}: ${is.length} fields, ${diff.length} changed`);
		if (diff.length) { bad++; console.log(diff.slice(0, 40).join('\n') + (diff.length > 40 ? `\n  and ${diff.length - 40} more` : '')); }
	}
	if (why || raised) {
		Object.assign(list, { format: now, why: why || `FORMAT went up to ${now}` });
		fs.writeFileSync(LIST, JSON.stringify(list, null, '\t') + '\n');
		console.log(`${path.relative(root, LIST)} written`);
	} else if (bad || now !== list.format) {
		if (now !== list.format) console.log(`FORMAT is ${now}, and shape.json was written for ${list.format}`);
		console.error(`FAIL a built map looks different to the game. Would this game still open and play a map that was built before the change?
  yes: node tools/world/shape.mjs --old-maps-play="why they still work"
  no:  raise FORMAT in game/scripts/core/maps.gd and format in tools/world/settings.mjs, build the maps again, then node tools/world/shape.mjs --new-format
Both maps have to be freshly built. See docs/maps.md, "A map that is a download of its own".`);
		process.exit(1);
	}
}
