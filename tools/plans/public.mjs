// Police and fire headquarters: three fire bays, the police floor, the city's radio shop, Kilocycle Radio Works, and, upstairs, the
// dispatch floor. `node tools/plans/public.mjs` writes game/data/life/sites/public_safety.json.
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { Building, level, protect, plant } from './auto.mjs';

const OUT = path.join(path.dirname(fileURLToPath(import.meta.url)), '../../game/data/life/sites/');
const B = [7, 12, 43, 46], flat = { collide: false }, bare = { floor: 'concrete', ceiling: 'none' };
const b = new Building({
	name: 'Public Safety Building', site: [0, 0, 45, 60], alarm: 'Public Safety Building Alarm', spawn: { pos: [27, 0.1, 44], yaw: 0 },
	description: 'Police and fire headquarters, with the dispatch floor upstairs and Kilocycle Radio Works at the back.',
	occupancy: { open: 0, close: 24, staff: 14, work_rooms: ['Apparatus Bay', 'Watch Room', 'Front Desk', 'Report Writing', 'Dispatch Floor', 'Radio Works', 'Day Room', 'Detectives', 'Booking'], visit_rooms: ['Public Lobby'], visitors_per_hour: 2, visit_minutes: 12, assembly: [27, 56] },
});
const hall = { circulation: true, ceiling_height: 2.75 };
// Only the engine bay is open to its roof: what is under the second floor has a ceiling.
const G = level(b, 0, 4.2, {
	outside: 'brick',
	rooms: {
		'Apparatus Bay': [7, 26, 23, 46, { ...bare, ceiling_height: 6.6, light_spacing: 5 }],
		'Turnout Gear': [7, 20, 11.5, 26, { ...bare, light_spacing: 4 }], Decontamination: [11.5, 20, 14.5, 26, { floor: 'tile' }], 'Air Pack Room': [14.5, 20, 17.5, 26, { ...bare, light_spacing: 3 }],
		'Stair W': [17.5, 20, 21, 26, { ceiling: 'none', floor: 'concrete' }], Passage: [21, 12, 23, 26, hall],
		'Radio Works': [7, 12, 17, 20, { ...bare, light_spacing: 3.4 }], 'Radio Works Link': [17, 18, 21, 20, { ...bare, light_spacing: 3 }], 'Radio Equipment': [17, 12, 21, 18, { ...bare, light_spacing: 3 }],
		'Cell 1': [23, 12, 25.5, 14.75, { ...bare, light_spacing: 2 }], 'Cell 2': [25.5, 12, 28, 14.75, { ...bare, light_spacing: 2 }], 'Cell 3': [28, 12, 30.5, 14.75, { ...bare, light_spacing: 2 }], 'Cell 4': [30.5, 12, 33, 14.75, { ...bare, light_spacing: 2 }],
		'Custody Store': [33, 12, 36, 14.75, { ...bare, light_spacing: 3 }], 'Custody Corridor': [23, 14.75, 36, 16.75, hall],
		'Interview 1': [23, 16.75, 28, 20.4, { floor: 'carpet' }], 'Interview 2': [23, 20.4, 28, 24, { floor: 'carpet' }], Booking: [28, 16.75, 36, 24], 'Sally Port': [36, 12, 43, 24, { ...bare, light_spacing: 4 }],
		'Corridor B': [23, 24, 43, 26, hall], 'Stair E': [23, 26, 27, 32, { ceiling: 'none', floor: 'concrete' }], 'Police Lockers': [27, 26, 33, 32, { floor: 'tile' }], Evidence: [33, 26, 38, 32, { ...bare, light_spacing: 3 }], 'Equipment Store': [38, 26, 43, 32, { ...bare, light_spacing: 3 }],
		'Corridor A': [23, 32, 43, 34, hall], 'Watch Room': [23, 34, 28, 40, { floor: 'carpet' }], Hall: [28, 34, 30, 40, hall], Briefing: [30, 34, 43, 40, { floor: 'carpet' }],
		'Public Lobby': [23, 40, 31, 46, { floor: 'tile_dark', win: [2.2, 0.4, 2.7] }], 'Front Desk': [31, 40, 37, 46, { floor: 'carpet' }], 'Report Writing': [37, 40, 43, 46, { floor: 'carpet' }],
	},
	open: [['Radio Works', 'Radio Works Link']],
	doors: [
		...[9.67, 15, 20.33].map((x) => [x, 46, 3.9, 'bay', { h: 4.4, color: 'red' }]), [22, 26, 1.2],
		[9.2, 26, 1.8, 'opening'], [13, 26, 0.95], [16, 26, 0.95], [19.25, 26, 0.95], [22, 12, 1.0], [21, 19, 0.95], [23, 25, 1.4, 'opening'],
		[12, 12, 3.4, 'bay', { h: 3.1, color: 'grey' }], [8.4, 12, 1.0], [17, 15.5, 0.95, 'glassdoor', { h: 2.15 }],
		...[24.25, 26.75, 29.25, 31.75].map((x) => [x, 14.75, 0.9, 'door', { open: false }]), [34.5, 14.75, 0.95, 'door', { open: false }], [36, 15.8, 1.0], [32, 16.75, 1.4, 'opening'],
		[28, 18.5, 0.95], [28, 22.2, 0.95], [30, 24, 1.0], [39.5, 12, 3.8, 'bay', { h: 3.2, color: 'grey' }], [39, 24, 1.0], [43, 25, 1.0],
		[30, 26, 0.95], [35.5, 32, 0.95], [40.5, 32, 0.95, 'door', { open: false }], [25, 32, 1.0], [30.5, 32, 0.95], [43, 33, 1.0],
		[23, 37, 0.95], [28, 36, 0.95], [29, 34, 1.4, 'opening'], [30, 37, 0.95], [29.5, 40, 0.95], [27, 46, 1.9, 'glassdoor', { h: 2.4 }], [31, 41.2, 0.95], [40, 40, 0.95], [33.5, 40, 0.95],
	],
});
const U = level(b, 4.2, 3.6, {
	outside: 'brick_tan', voids: [[7, 26, 23, 46]],
	rooms: {
		...Object.fromEntries([7, 9.7, 12.4, 15.1, 17.8, 20.4].map((x, i) => [`Bunk Room ${i + 1}`, [x, 12, [9.7, 12.4, 15.1, 17.8, 20.4, 23][i], 16, { floor: 'carpet', win: [1.2, 0.9, 2.2] }]])),
		'Quarters Corridor': [7, 16, 23, 18, hall], 'Day Room': [7, 18, 17.5, 26], 'Linen Store': [17.5, 18, 21, 20], 'Stair W 2': [17.5, 20, 21, 26, { ceiling: 'none', floor: 'none' }], Landing: [21, 18, 23, 26, hall],
		Showers: [23, 12, 29, 18, { floor: 'tile' }], Fitness: [29, 12, 36, 18], 'Plant Room': [36, 12, 43, 18, { ...bare, light_spacing: 4 }], 'Corridor C': [23, 18, 43, 20, hall],
		'Dispatch Break': [23, 20, 29, 26], 'Dispatch Electronics': [27, 26, 29, 32, { ...bare, light_spacing: 3 }], 'Dispatch Floor': [29, 20, 43, 32, { floor: 'carpet', ceiling_height: 3.05 }], 'Stair E 2': [23, 26, 27, 32, { ceiling: 'none', floor: 'none' }],
		'Corridor D': [23, 32, 43, 34, hall], 'Fire Chief': [23, 34, 27.5, 40, { floor: 'carpet' }], Prevention: [27.5, 34, 32, 40, { floor: 'carpet' }], 'Upper Hall': [32, 34, 34, 46, hall], 'Police Chief': [34, 34, 38.5, 40, { floor: 'carpet' }], 'Radio and IT': [38.5, 34, 43, 40, { floor: 'carpet' }],
		Operations: [23, 40, 32, 46, { floor: 'carpet' }], Detectives: [34, 40, 43, 46, { floor: 'carpet' }],
	},
	open: [['Quarters Corridor', 'Landing']],
	doors: [
		...[8.35, 11.05, 13.75, 16.45, 19.1, 21.7].map((x) => [x, 16, 0.9]), [12, 18, 0.95], [19.2, 18, 0.95], [21, 24.9, 1.0], [23, 19, 1.4, 'opening'],
		[26, 18, 0.95], [32, 18, 0.95], [40, 18, 0.95], [26, 20, 0.95], [31, 20, 1.0], [29, 29, 0.95], [25, 32, 1.0], [36, 32, 1.0], [25, 34, 0.95], [29.8, 34, 0.95], [33, 34, 1.4, 'opening'], [36.2, 34, 0.95], [40.7, 34, 0.95], [32, 43, 0.95], [34, 43, 0.95],
	],
});
for (const r of G.R) if (r.name !== 'Apparatus Bay' && !r.name.startsWith('Stair') && r.o.ceiling === 'none') { const q = G.g.rooms[r.name]; delete q.ceiling; delete q.light_spacing; q.ceiling_height = 3.4; }
b.switchback([17.5, 20, 21, 26], 0, 4.2, 's');
b.switchback([23, 26, 27, 32], 0, 4.2, 's');
b.roof([7, 12, 43, 25.8], 7.8, 0.8, 'brick_tan');
b.roof([23.2, 25.8, 43, 46], 7.8, 0.8, 'brick_tan');
b.roof([7, 26, 22.8, 46], 6.6, 0.6, 'brick');
b.pave([0, 46, 45, 59.6], 'concrete', 0.0);
b.pave([0, 0, 7, 46], 'asphalt');
b.pave([7, 0, 45, 12], 'asphalt');
b.pave([43, 12, 45, 46], 'concrete');

// ---- Fire: the bays, gear and air.
b.model('hose_rack', [11.8, 0, 26.17], [12.2 - 0.3, 2.0, 26.8], 's');
b.model('turnout_rack', [7.17, 0, 20.4], [7.72, 2.0, 25.4], 'e');
b.model('turnout_rack', [10.8, 0, 20.4], [11.35, 2.0, 25.0], 'w');
b.model('washer', [11.65, 0, 20.2], [12.45, 1.2, 20.9], 's');
b.model('washer', [12.5, 0, 20.2], [13.3, 1.2, 20.9], 's', { dryer: true });
b.model('compressor', [14.7, 0, 20.2], [16.4, 1.5, 21.0], 's');
b.model('workbench', [7.17, 0, 38.0], [7.85, 1.95, 41.0], 'e');
b.model('tool_chest', [7.18, 0, 42.0], [7.75, 1.1, 43.0], 'e');
// ---- The radio shop: bench, racks, parts.
b.model('workbench', [7.6, 0, 19.1], [12.4, 1.95, 19.83], 'n');
b.model('desk', [13.4, 0, 18.7], [15.2, 0.76, 19.6], 'n');
b.model('wire_rack', [7.17, 0, 14.0], [7.72, 2.0, 17.6], 'e');
b.model('wire_rack', [17.4, 0, 19.35], [20.2, 2.0, 19.85], 'n');
b.model('whiteboard', [16.86, 0.95, 16.9], [16.9, 2.15, 19.0], 'w', flat);
for (const x of [17.4, 18.2, 19.0, 19.8]) b.model('server_rack', [x, 0, 14.0], [x + 0.7, 2.1, 15.0], 's');
b.model('panelboard', [17.3, 0, 12.15], [18.9, 2, 12.45], 's');
// ---- Police: custody, lockers, briefing, reports.
for (const x of [23.2, 25.7, 28.2, 30.7]) b.model('bench', [x, 0, 12.17], [x + 2.1, 0.45, 12.8], 's');
b.model('reception', [30.2, 0, 19.0], [34.2, 1.1, 20.2], 's');
b.model('bench', [28.2, 0, 17.2], [28.75, 0.45, 19.2 - 1.3], 'e');
for (const z of [17.9, 21.6]) b.model('meeting_table', [24.4, 0, z], [26.4, 0.76, z + 1.0], 'n', { surface: 'wood' });
for (const z of [26.17, 31.35]) b.model('lockers', [27.2, 0, z], [z > 30 ? 29.6 : 29.2, 1.85, z + 0.47], z > 30 ? 'n' : 's', { color: 'blue', tiers: 1 });
b.model('lockers', [32.35, 0, 27.0], [32.83, 1.85, 31.0], 'w', { color: 'blue', tiers: 1 });
b.model('bench', [29.4, 0, 28.8], [31.4, 0.45, 29.2], 's');
b.model('wire_rack', [33.17, 0, 26.6], [33.72, 2.0, 31.4], 'e');
b.model('wire_rack', [36.0, 0, 26.17], [37.8, 2.0, 26.72], 's');
b.model('wire_rack', [42.28, 0, 26.6], [42.83, 2.0, 31.4], 'w');
for (const z of [35.6, 36.9, 38.2]) for (const x of [33.2, 35.4, 37.6]) b.model('meeting_table', [x, 0, z], [x + 1.6, 0.74, z + 0.5], 'e', { surface: 'wood' });
b.model('projector_screen', [42.8, 0.9, 35.6], [42.84, 2.5, 38.4], 'w', flat);
b.model('reception', [30.15, 0, 42.2], [31.0 - 0.2, 1.1, 45.2], 'w');
b.model('desk', [33, 0, 44.8], [34.8, 0.76, 45.7], 'n', { surface: 'wood' });
b.model('file_cabinet', [36.25, 0, 42.4], [36.87, 1.32, 42.86], 'w');
b.model('file_cabinet', [36.25, 0, 42.9], [36.87, 1.32, 43.36], 'w');
for (const x of [38, 40.4]) for (const z of [41.6, 44.6]) b.model('desk', [x, 0, z], [x + 1.6, 0.76, z + 0.8], 'n', { surface: 'wood' });
b.model('bench', [23.3, 0, 41.2], [23.85, 0.45, 43.4], 'e');
b.model('trophy_case', [25.4, 0, 40.17], [27.4, 1.9, 40.65], 's');
b.model('plant', [23.3, 0, 45.0], [24.0, 1.7, 45.7], 'n', { kind: 'ficus' });
b.model('desk', [23.4, 0, 38.2], [25.2, 0.76, 39.1], 'n', { surface: 'wood' });
b.model('notice_board', [28.1, 1.2, 37.4], [28.13, 2.1, 39.2], 'e', flat);
// ---- Upstairs: bunks, day room, dispatch, offices.
const Y = 4.2, up = (m, x0, z0, x1, z1, h, f, o) => b.model(m, [x0, Y, z0], [x1, Y + h, z1], f, o);
[7, 9.7, 12.4, 15.1, 17.8, 20.4].forEach((x) => { up('bunk', x + 0.2, 12.3, x + 1.15, 14.3, 0.95, 's', { cloth: 'fabric_blue' }); });
up('stove', 7.2, 18.17, 8.1, 18.85, 1.95, 's'); up('kitchenette', 8.2, 18.17, 10.8, 18.8, 0.9, 's'); up('fridge', 14.2, 18.17, 15.1, 18.95, 1.9, 's'); up('fridge', 15.2, 18.17, 16.1, 18.95, 1.9, 's');
up('meeting_table', 8.4, 20.6, 12.4, 21.8, 0.76, 'n', { surface: 'wood' });
for (const x of [8, 10.2, 12.4, 14.6]) up('sofa', x, 23.6, x + 0.95, 24.5, 0.95, 'e', { cloth: 'leather' });
up('tv_stand', 16.95, 22.6, 17.4, 24.6, 1.45, 'w');
for (const x of [23.3, 24.9]) up('toilet_stall', x, 12.17, x + 1.45, 13.8, 1.8, 's', { both: false, wall_side: 1 });
up('vanity', 27, 12.17, 28.8, 12.7, 1.95, 's');
for (const x of [29.8, 31.4, 33.0]) up('treadmill', x, 12.6, x + 0.9, 14.6, 1.4, 's');
up('kitchenette', 23.2, 25.1, 25.6, 25.83, 0.95, 'n'); up('fridge', 25.8, 25.0, 26.7, 25.83, 1.9, 'n'); up('meeting_table', 25, 21.8, 27, 22.8, 0.76, 'n', { surface: 'wood' });
up('desk', 35.1, 28.6, 36.9, 29.5, 0.76, 'n', { surface: 'metal' });
up('server_rack', 27.4, 26.4, 28.4, 27.1, 2.1, 'e'); up('server_rack', 27.4, 27.2, 28.4, 27.9, 2.1, 'e');
for (const [x, z] of [[23.9, 37.6], [28.3, 37.6], [35.4, 37.6], [39.8, 37.6]]) up('desk', x, z, x + 1.8, z + 0.9, 0.76, 'n', { surface: 'wood' });
for (const x of [23.12, 27.62, 34.12]) up('bookcase', x, 35.4, x + 0.33, 37.0, 1.9, 'e', { wood: 'walnut' });
up('meeting_table', 24.6, 42.2, 29.6, 43.6, 0.76, 'n', { surface: 'wood' }); up('whiteboard', 23.12, 41.6, 23.16, 44.4, 2.15, 'e', flat);
for (const x of [35.2, 37.8, 40.4]) for (const z of [41.4, 44.4]) up('desk', x, z, x + 1.6, z + 0.8, 0.76, 'n', { surface: 'wood' });
b.model('shop_sign', [8.4, 5.15, 46.18], [21.6, 6.1, 46.26], 's', { ...flat, text: 'FIRE HEADQUARTERS' });
b.model('shop_sign', [32, 3.25, 46.18], [42, 4.05, 46.26], 's', { ...flat, text: 'POLICE' });
b.model('shop_sign', [23.6, 3.25, 46.18], [30.4, 4.05, 46.26], 's', { ...flat, text: 'PUBLIC SAFETY' });

protect(b, G, { B, pull: 'pull_wedgeline' });
protect(b, U, { B, pull: 'pull_wedgeline' });
plant(b, G, { panel: ['Watch Room', 'n', 26.2], annunciator: ['Public Lobby', 's', 25.2], riser: [35.4, 12.7], B, fdc: 38 });
G.g.side('fire_extinguisher_abc', 'Apparatus Bay', 'w', 30, 1.1); G.g.side('fire_extinguisher_abc', 'Corridor A', 'n', 37.6, 1.1); G.g.side('fire_extinguisher_abc', 'Radio Works', 'n', 15.4, 1.1);
U.g.side('fire_extinguisher_k', 'Day Room', 'n', 11.6 + 1.6, 1.1); U.g.side('fire_extinguisher_abc', 'Corridor C', 's', 34, 1.1); U.g.side('fire_extinguisher_co2', 'Dispatch Electronics', 'n', 28.6, 1.1);
b.hot('Day room stove (cooking oil)', 7.65, Y + 1.0, 18.5, 'K');
b.hot('Bunk room bedding', 10.4, Y + 0.6, 13.2);
b.hot('Radio equipment rack', 18.6, 1.4, 14.5, 'C');
b.hot('Locker room towel bin', 32.6, 0.4, 26.6);
b.hot('Front desk waste bin', 35.2, 0.2, 45.3);
b.m.drives = [[15, 7], [3.2, 2.7], [35, 0.01]].slice(0, 2);
b.m.base = { trade: 'radio', desk: [14.3, 0.76, 19.15], face: 'n', building: B, shop: [7, 12, 17, 20], office: [7, 12, 17, 20], parts: [17, 18, 21, 20], yard: [7, 0, 45, 12], lane: [0, 7], bays: [[12, 16]], front: 60, tall: 4.2,
	rigs: [{ kind: 'engine', at: [9.67, 37] }, { kind: 'ladder', at: [15, 36.4] }, { kind: 'engine', at: [20.33, 37] }], dispatch: [29, 20, 43, 32], console: [36, Y + 0.76, 29.05], console_face: 'n', tower: [41, 2.8] };
b.write(`${OUT}public_safety.json`);
console.log('public_safety', b.m.devices.length, 'devices');
