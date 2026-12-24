// The phone carrier's sites on a finished map: towers of its own, a downtown roof, a place on the water tower, and
// small cells on street lights. Writes cell.json beside world.json, after radio.json is there.
//   node tools/world/cell_map.mjs [map]
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { survey } from './radio_map.mjs';

const WANT = [
	{ id: 'mill', name: 'Mill District', kind: 'roof', at: [900, -350], height: 30 },
	{ id: 'north', name: 'North End', kind: 'monopole', at: [400, -2300], height: 38 },
	{ id: 'east', name: 'East Gate', kind: 'monopole', at: [2500, 800], height: 38 },
	{ id: 'west', name: 'West Hill', kind: 'lattice', at: [-2300, -700], height: 42 },
	{ id: 'south', name: 'South End', kind: 'monopole', at: [700, 2150], height: 38 },
	{ id: 'far', name: 'Farrow Road', kind: 'lattice', at: [-2700, 1900], height: 42 },
	{ id: 'ridge', name: 'Ridge', kind: 'monopole', at: [2900, -1400], height: 38 },
];
const SMALL = 26, APART = 230;

export function writeCell(dir, districtAt, map = survey(dir), want = WANT) {
	const { W, ground, place, block, lamps, tower } = map;
	const radio = JSON.parse(fs.readFileSync(path.join(dir, 'radio.json'))).sites, sites = [];
	for (const s of radio) block(s.p[0], s.p[2], 30);
	for (const w of want) { const s = place({ ...w, not: radio.map((q) => [q.p[0], q.p[2]]) }); block(s.p[0], s.p[2], 30); sites.push(s); }
	if (tower) {
		// The cabinets stand beside the tower's door: the middle of the plot is 4.2 m to its left and 2.4 m before it.
		const turn = Math.atan2(-tower.f[0], -tower.f[1]), co = Math.cos(turn), si = Math.sin(turn), at = (x, z) => [tower.p[0] + (x + 4.2) * co + (z - 2.4) * si, tower.p[2] - (x + 4.2) * si + (z - 2.4) * co];
		const c = at(0, 0), top = Math.max(...[[2, 0], [6, 0], [2, 7], [6, 7], [4, 3]].map((q) => ground(...at(...q))));
		sites.push({ id: 'water', name: 'Water Tower', kind: 'water', p: [c[0], top + 0.05, c[1]], ground: tower.p[1], height: 36, turn, foot: tower.p[1] });
	}
	// Small cells where people walk: near the middle first, and not on each other's heels.
	const mid = [700, 0], small = [];
	for (const l of lamps.filter((q) => 'downtown mill office retail urban'.split(' ').includes(districtAt([q.p[0], q.p[2]]))).sort((a, b) => Math.hypot(a.p[0] - mid[0], a.p[2] - mid[1]) - Math.hypot(b.p[0] - mid[0], b.p[2] - mid[1]))) {
		if (small.length === SMALL) break;
		if (small.some((q) => Math.hypot(q.p[0] - l.p[0], q.p[2] - l.p[2]) < APART + small.length * 9)) continue;
		let near = 1e9, street = '';
		for (const e of W.edges) if (e.name) for (let i = 0; i < e.pts.length; i += 2) { const d = Math.hypot(e.pts[i] - l.p[0], e.pts[i + 1] - l.p[2]); if (d < near) { near = d; street = e.name; } }
		small.push({ id: `s${small.length + 1}`, street, p: l.p.map((v) => +v.toFixed(3)), f: l.f.map((v) => +v.toFixed(4)), pole: l.name });
	}
	fs.writeFileSync(path.join(dir, 'cell.json'), JSON.stringify({ format: 1, sites, small }));
	return { sites, small };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const id = process.argv[2] || 'merrimack', map = (await import(`./maps/${id}.mjs`)).default, out = writeCell(path.resolve(import.meta.dirname, '../../game/maps', id), map.districtAt, undefined, map.cell);
	for (const s of out.sites) console.log(s.id.padEnd(8), s.kind.padEnd(9), s.p.map((v) => v.toFixed(1)).join(', '), ' ground', s.ground.toFixed(1), ' height', s.height.toFixed(1), s.half || '');
	console.log(out.small.length, 'small cells:', out.small.map((s) => `${s.street} ${s.pole}`).join('; '));
}
