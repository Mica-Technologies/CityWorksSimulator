// The corner store: drinks along one wall, two runs of shelves, a coffee counter at the back and the till by the
// door. `node tools/plans/stores.mjs` writes game/data/life/sites/corner_store.json. Each store on the map has its
// own name, brick and awning, which the game puts in: see scripts/needs/upkeep.gd. The fuel station is the same store
// behind a forecourt, fuel_station.json; its canopy, pumps and price sign come from scripts/fuel/fuel_station.gd.
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { Building, level, protect, plant } from './auto.mjs';

const OUT = path.join(path.dirname(fileURLToPath(import.meta.url)), '../../game/data/life/sites/');
const B = [8, 3, 20, 13], W = 28, D = 27, flat = { collide: false }, bare = { floor: 'concrete', ceiling: 'none', win: 0, light_spacing: 3 };
const b = new Building({
	name: 'Corner Store', site: [0, 0, W, D], alarm: 'Corner Store Alarm', spawn: { pos: [14, 0.1, 17], yaw: 0 },
	description: 'A small corner store with cold drinks, hot coffee, sandwiches and a few shelves of everything else.',
	occupancy: { open: 0, close: 24, staff: 2, work_rooms: ['Sales Floor'], visit_rooms: ['Sales Floor'], visitors_per_hour: 12, visit_minutes: 5, assembly: [4, 23] },
});
const L = level(b, 0, 4, {
	outside: 'brick',
	rooms: {
		'Sales Floor': [8, 6, 20, 13, { win: 0, ceiling_height: 3.1 }],
		'Stock Room': [8, 3, 14, 6, bare],
		Restroom: [14, 3, 16.5, 6, { floor: 'tile', win: 0 }],
		Electrical: [16.5, 3, 20, 6, bare],
	},
	doors: [
		[14, 13, 1.8, 'glassdoor', { h: 2.3 }], [10.6, 13, 2.6, 'window', { sill: 0.5, h: 2.3 }], [17.4, 13, 2.6, 'window', { sill: 0.5, h: 2.3 }],
		[10.6, 6, 0.95], [15.2, 6, 0.95], [18.4, 6, 0.95], [9.5, 3, 1.0],
	],
});
b.roof(B, 4, 0.6, 'brick');
b.pave([8, 13, 20, 14.6], 'concrete', 0);
b.pave([1, 14.6, W - 1, D - 0.4], 'asphalt');
b.pave([20.4, 3, 24, 7], 'concrete', 0);
// The front.
b.model('awning', [9.2, 2.38, 13.15], [18.8, 3.02, 14.15], 's', flat);
b.model('shop_sign', [10.2, 3.15, 13.15], [17.8, 3.75, 13.29], 's', { ...flat, text: 'CORNER STORE' });
b.model('mat', [13.1, 0, 11.6], [14.9, 0.015, 12.7], 'n', flat);
// Cold drinks on the west wall, the shelves, the coffee counter at the back.
b.model('cooler', [8.15, 0, 7.4], [8.95, 2.1, 11.6], 'e');
b.model('gondola', [10.7, 0, 8.1], [11.7, 1.4, 11.3], 'e');
b.model('gondola', [13.1, 0, 8.1], [14.1, 1.4, 11.0], 'e', { seed: 3 });
b.model('kitchenette', [11.9, 0, 6.17], [14.3, 0.95, 6.85], 's');
// The till, with what is kept behind it.
b.model('checkout', [16.4, 0, 9.4], [17.1, 0.95, 12.0], 'w');
b.model('gondola', [19.3, 0, 8.8], [19.83, 1.9, 12.4], 'w', { both: false, seed: 5 });
b.model('notice_board', [16.0, 1.2, 6.07], [17.2, 2.0, 6.1], 's', flat);
// The back rooms.
b.model('wire_rack', [11.6, 0, 3.17], [13.8, 2, 3.72], 's');
b.model('cartons', [8.2, 0, 4.6], [9.2, 0.95, 5.6], 'e');
b.model('toilet_stall', [14.2, 0, 3.17], [15.7, 1.8, 4.8], 's', { both: false, wall_side: -1 });
b.model('vanity', [15.83, 0, 4.3], [16.35, 1.95, 5.5], 'w');
b.model('panelboard', [17.4, 0, 3.15], [18.8, 2, 3.45], 's');
b.model('dumpster', [21.2, 0, 3.8], [22.8, 1.5, 6.0], 's');
protect(b, L, { B });
plant(b, L, { panel: ['Electrical', 'e', 4.8], annunciator: ['Sales Floor', 's', 12.5], riser: [19.5, 3.5], B, fdc: 8.7, bell: 19.4 });
L.g.side('fire_extinguisher_abc', 'Sales Floor', 'w', 12.3, 1.1);
L.g.side('fire_extinguisher_abc', 'Stock Room', 'e', 5.2, 1.1);
b.hot('Coffee counter', 12.4, 1.05, 6.5);
b.hot('Stock room boxes', 8.7, 0.5, 5.1);
b.hot('Electrical room panelboard', 18.1, 1.2, 3.5, 'C');
b.m.front = 's';
b.m.drives = [[22.6, 3.2]];
b.write(`${OUT}corner_store.json`);
console.log('corner_store', b.m.site, b.m.devices.length, 'devices', b.m.props.length, 'props');

// The fuel station: the store at the back of a deeper lot, with a way in at each end so that a truck can drive through.
{
	const m = structuredClone(b.m), dx = 9, W2 = 46, D2 = 44, r2 = (v) => Math.round(v * 100) / 100, east = (r) => { for (let i = 0; i < r.length; i += 2) r[i] = r2(r[i] + dx); };
	Object.assign(m, { name: 'Fuel Station', description: 'A fuel station with gasoline and diesel under a high canopy, and a small store behind it.', site: [0, 0, W2, D2], drives: [[7, 3.5], [39, 3.5]] });
	m.systems[0].name = 'Fuel Station Alarm';
	m.spawn.pos = [14 + dx, 0.1, 16.4];
	m.occupancy.assembly = [6, 17];
	for (const q of m.hotspots) q.pos[0] = r2(q.pos[0] + dx);
	for (const f of m.floors) {
		for (const r of f.rooms) { east(r.rect); for (const l of r.wall_lights || []) l[0] = r2(l[0] + dx); }
		for (const w of f.walls) { east(w.a); east(w.b); }
	}
	for (const r of m.roofs) east(r.rect);
	for (const p of m.props) { p.box[0] = r2(p.box[0] + dx); p.box[3] = r2(p.box[3] + dx); }
	for (const d of m.devices) { d.at[0] = r2(d.at[0] + dx); if (d.label_at) d.label_at[0] = r2(d.label_at[0] + dx); }
	for (const r of m.paving) east(r.rect);
	m.paving[1].rect = [1, 14.6, W2 - 1, D2 - 0.4];
	b.m = m;
	b.write(`${OUT}fuel_station.json`);
	console.log('fuel_station', m.site, m.devices.length, 'devices', m.props.length, 'props');
}
