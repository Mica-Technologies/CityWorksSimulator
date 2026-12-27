// Packs a built map into one file that players add to the game: node tools/pack_map.mjs <id> <version>
// It goes to export/packages. The game's side is game/scripts/core/map_packs.gd. The file is a plain zip with one folder, named
// after the map. It ends in .citymap because a browser may unpack a .zip by itself, and leave the player with a folder.
//   --from=<folder>  a map that was built elsewhere      --to=<file>  another name for the pack
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';

const root = path.resolve(import.meta.dirname, '..'), said = (k) => process.argv.find((a) => a.startsWith(`--${k}=`))?.slice(k.length + 3);
const [id, version] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
if (!/^[a-z0-9_]{1,40}$/.test(id || '') || !/^\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?$/.test(version || '')) { console.error('node tools/pack_map.mjs <id> <version> [--from=folder] [--to=file]'); process.exit(1); }
const from = fs.realpathSync(path.resolve(said('from') || path.join(root, 'game', 'maps', id))), to = path.resolve(said('to') || path.join(root, 'export', 'packages', `CityWorksSimulator-${version}-map-${id}.citymap`));
const info = JSON.parse(fs.readFileSync(path.join(from, 'map.json'), 'utf8'));
if (info.id !== id) { console.error(`${from} holds the map ${info.id}, not ${id}`); process.exit(1); }

// The street names that the dispatcher says there go along, and not with the game. A map without them says voice: ''.
const bank = path.join(root, 'game', 'sounds', 'maps', id), voice = info.voice === '' ? {} : { 'voice.bin': bank + '.bank', 'voice.json': bank + '.json' };
for (const f of Object.values(voice)) if (!fs.existsSync(f)) { console.error(`The dispatcher's recordings for ${id} are not there: ${path.relative(root, f)}. Record them (tools/voice/README.md), or say voice: '' in the map's settings.`); process.exit(1); }

// map.json comes first: the game reads it to say what is in the pack.
const files = fs.readdirSync(from, { recursive: true }).map((f) => f.split(path.sep).join('/')).filter((f) => f !== 'map.json' && !/^voice\.(bin|json)$/.test(f) && !path.posix.basename(f).startsWith('.') && fs.statSync(path.join(from, f)).isFile()).concat(Object.keys(voice)).sort();
fs.mkdirSync(path.dirname(to), { recursive: true });
const out = fs.openSync(to + '.part', 'w'), index = [];
let at = 0;
const put = (b) => { fs.writeSync(out, b); at += b.length; };
/** The fields that stand both before a file and in the list at the end. The date is always the same, so the same map gives the same pack. */
const fields = (e) => { const b = Buffer.alloc(26); b.writeUInt16LE(20, 0); b.writeUInt16LE(0x800, 2); b.writeUInt16LE(e.how, 4); b.writeUInt16LE(0x21, 8); b.writeUInt32LE(e.crc, 10); b.writeUInt32LE(e.packed, 14); b.writeUInt32LE(e.size, 18); b.writeUInt16LE(e.name.length, 22); return b; };
const sign = (n) => { const b = Buffer.alloc(4); b.writeUInt32LE(n); return b; };
for (const f of ['map.json', ...files]) {
	const raw = f === 'map.json' ? Buffer.from(JSON.stringify({ ...info, made: version }, null, '\t')) : fs.readFileSync(voice[f] || path.join(from, f)), small = zlib.deflateRawSync(raw, { level: 9 }), how = small.length < raw.length ? 8 : 0, data = how ? small : raw;
	const e = { name: Buffer.from(`${id}/${f}`), how, crc: zlib.crc32(raw), packed: data.length, size: raw.length, at };
	put(sign(0x04034b50)); put(fields(e)); put(e.name); put(data);
	index.push(e);
}
const list = at;
for (const e of index) {
	const more = Buffer.alloc(14);
	more.writeUInt32LE(e.at, 10);
	put(sign(0x02014b50)); put(Buffer.from([20, 0])); put(fields(e)); put(more.subarray(0, 14)); put(e.name);
}
const end = Buffer.alloc(18), long = at - list;
end.writeUInt16LE(index.length, 4); end.writeUInt16LE(index.length, 6); end.writeUInt32LE(long, 8); end.writeUInt32LE(list, 12);
put(sign(0x06054b50)); put(end);
fs.closeSync(out);
// Past these a plain zip cannot count.
if (index.length > 65535 || at > 0xffffffff) { fs.rmSync(to + '.part'); console.error('The map is too large for one pack.'); process.exit(1); }
fs.renameSync(to + '.part', to);
const spoken = index.filter((e) => /\/voice\.\w+$/.test(e.name)).reduce((n, e) => n + e.packed, 0);
console.log(`${path.basename(to)}: ${index.length} files, ${(at / 1e6).toFixed(0)} MB, ${spoken ? `${(spoken / 1e6).toFixed(1)} MB of it recordings` : 'without recordings'}`);
