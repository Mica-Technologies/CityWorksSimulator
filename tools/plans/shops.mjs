// The home base of each trade: an office with a desk, a break room, parts, and bays for the trucks, on a lot
// with a yard behind. `node tools/plans/shops.mjs` writes game/data/life/sites/base_<trade>.json. What makes
// each its own (signal heads, poles, transformers, salt) is put in by the game: see scripts/bases/.
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { Building, level, protect, plant } from './auto.mjs';

const OUT = path.join(path.dirname(fileURLToPath(import.meta.url)), '../../game/data/life/sites/');
const write = (b, id) => { b.write(`${OUT}${id}.json`); console.log(id, b.m.site, b.m.devices.length, 'devices', b.m.props.length, 'props'); };
const flat = { collide: false };

/** bays: how many. tall: height of the bays. deep: depth of the building. yard: depth of the yard behind. */
function shop({ id, trade, name, sign, sub, what, bays, bw = 5.6, tall = 6.4, deep = 18, yard = 18, apron = 15, outside = 'brick', door = 'grey', carpet = 'carpet', staff = 4 }) {
	const X = 4, Z = yard, O = X + 12, E = O + bays * bw, S = Z + deep, W = E + 9, D = S + apron, B = [X, Z, E, S];
	const b = new Building({
		name, description: what, site: [0, 0, W, D], alarm: `${name} Alarm`, spawn: { pos: [X + 5, 0.1, S - 3], yaw: 0 },
		occupancy: { open: 6, close: 18, staff, work_rooms: ['Office', 'Shop', 'Parts Room'], visit_rooms: ['Office'], visitors_per_hour: 0.5, visit_minutes: 12, assembly: [X + 3, D - 3] },
	});
	const h = Z + deep - 11;           // the hall, between the office and the rooms behind it
	const L = level(b, 0, 4, {
		outside,
		rooms: {
			Office: [X, h + 2, O, S, { floor: carpet }],
			Hall: [X, h, O, h + 2, { circulation: true, ceiling_height: 2.75 }],
			'Break Room': [X, Z, X + 5, h],
			Restroom: [X + 5, Z, X + 7.6, h, { floor: 'tile' }],
			'Parts Room': [X + 7.6, Z + 2.6, O, h, { floor: 'concrete', ceiling: 'none', light_spacing: 4 }],
			Electrical: [X + 7.6, Z, O, Z + 2.6, { floor: 'concrete', ceiling: 'none', light_spacing: 3 }],
			Shop: [O, Z, E, S, { floor: 'concrete', ceiling: 'none', ceiling_height: tall, light_spacing: 5 }],
		},
		doors: [
			[X + 3, S, 1.8, 'glassdoor', { h: 2.3 }], [X, h + 1, 1.0],
			[X + 9.5, h + 2, 0.95], [X + 2.5, h, 0.95], [X + 6.3, h, 0.95], [X + 10, h, 0.95], [O, h + 1, 1.0], [O, Z + 1.3, 0.95, 'door', { open: false }], [O, h - 1.6, 1.4, 'opening'],
			...Array.from({ length: bays }, (_, i) => [O + bw * (i + 0.5), S, 4.5, 'bay', { h: tall - 1.4, color: door }]),
			[O + bw * (bays - 0.5), Z, 4.5, 'bay', { h: tall - 1.4, color: door }], [O + 1.4, Z, 1.0],
			...(bays > 2 ? [[E, S - 2.2, 1.0]] : []),
		],
	});
	b.roof([X, Z, O - 0.3, S], 4, 0.6, outside);
	b.roof([O, Z, E, S], tall, 0.5, outside);
	b.pave([0, S, W, D - 0.4], 'asphalt');
	b.pave([E, 0, W, S], 'asphalt');
	b.pave([0, 0, E, Z], 'asphalt');
	b.pave([X + 1.6, S, X + 4.4, D - 0.4], 'concrete', 0.02);
	b.pave([O, S, E, S + 3], 'concrete', 0.0);
	// The office: the desk with the computer, a second one, the board and somewhere to wait.
	const deskAt = [X + 9.2, S - 3.6];
	b.model('desk', [X + 8.3, 0, S - 4.05], [X + 10.1, 0.76, S - 3.15], 's');
	b.model('desk', [X + 8.3, 0, S - 1.35], [X + 10.1, 0.76, S - 0.45], 'n', { surface: 'wood' });
	b.model('file_cabinet', [O - 0.75, 0, S - 2.6], [O - 0.13, 1.32, S - 2.12], 'w');
	b.model('file_cabinet', [O - 0.75, 0, S - 2.1], [O - 0.13, 1.32, S - 1.62], 'w');
	b.model('sofa', [X + 0.15, 0, h + 3.4], [X + 1.05, 0.84, h + 5.4], 'e', { cloth: 'fabric_grey' });
	b.model('coffee_table', [X + 1.6, 0, h + 3.8], [X + 2.2, 0.42, h + 5.0], 'e');
	b.model('plant', [X + 0.25, 0, h + 2.3], [X + 0.95, 1.7, h + 3.0], 'n', { kind: 'snake' });
	b.model('notice_board', [X + 4.6, 1.15, h + 2.1], [X + 6.6, 2.1, h + 2.13], 's', flat);
	b.model('whiteboard', [O - 0.14, 0.95, h + 3.2], [O - 0.1, 2.15, h + 5.6], 'w', flat);
	b.model('water_cooler', [X + 7.3, 0, h + 2.15], [X + 7.7, 1.25, h + 2.5], 's');
	b.model('mat', [X + 2.1, 0, S - 1.5], [X + 3.9, 0.015, S - 0.3], 'n', flat);
	// The break room.
	b.model('kitchenette', [X + 0.6, 0, Z + 0.17], [X + 3.4, 0.95, Z + 0.85], 's');
	b.model('fridge', [X + 3.6, 0, Z + 0.17], [X + 4.45, 1.9, Z + 0.95], 's');
	b.model('meeting_table', [X + 1.3, 0, Z + 3.0], [X + 3.4, 0.76, Z + 4.0], 'n', { surface: 'wood' });
	b.model('vending', [X + 0.15, 0, h - 1.4], [X + 0.95, 1.85, h - 0.4], 'e');
	b.model('toilet_stall', [X + 5.9, 0, Z + 0.17], [X + 7.4, 1.8, Z + 1.8], 's', { both: false, wall_side: -1 });
	b.model('vanity', [X + 5.1, 0, Z + 3.0], [X + 5.62, 1.95, Z + 4.6], 'e');
	b.model('panelboard', [X + 8.2, 0, Z + 0.15], [X + 9.8, 2, Z + 0.45], 's');
	// Parts.
	for (const z of [Z + 2.85, h - 0.75]) if (z < h - 2.2 || z > Z + 3) b.model('wire_rack', [X + 7.8, 0, z], [X + (z > h - 2 ? 9.3 : 11.8), 2.0, z + 0.55], z > h - 2 ? 'n' : 's');
	// The shop floor.
	b.model('workbench', [O + 2.4, 0, Z + 0.2], [O + 5.0, 1.95, Z + 0.9], 's');
	b.model('tool_chest', [O + 0.18, 0, h + 2.4], [O + 0.75, 1.1, h + 3.4], 'e');
	b.model('lockers', [O + 0.17, 0, S - 5.0], [O + 0.65, 1.95, S - 2.4], 'e', { color: 'grey', tiers: 1 });
	b.model('compressor', [E - 1.1, 0, S - 9.4], [E - 0.2, 1.5, S - 7.6], 'w');
	b.model('pallet_rack', [E - 1.25, 0, Z + 1.2], [E - 0.2, Math.min(4.2, tall - 1.2), Z + 6.6], 'w');
	b.model('shop_sign', [X + 4.9, 2.95, S + 0.18], [X + 11.6, 3.72, S + 0.26], 's', { ...flat, text: sign });
	if (sub) b.model('shop_sign', [O + 0.8, tall - 1.1, S + 0.18], [O + Math.min(9, bays * bw - 0.8), tall - 0.3, S + 0.26], 's', { ...flat, text: sub });
	protect(b, L, { B });
	plant(b, L, { panel: ['Electrical', 'e', Z + 2.2], annunciator: ['Office', 's', X + 1.4], riser: [O - 0.5, Z + 0.6], B, fdc: X + 0.9, bell: X + 0.5 });
	L.g.side('fire_extinguisher_abc', 'Shop', 'e', S - 6, 1.1);
	L.g.side('fire_extinguisher_abc', 'Shop', 'w', Z + 3.6, 1.1);
	L.g.side('fire_extinguisher_abc', 'Hall', 'n', X + 8.6, 1.1);
	b.hot('Break room microwave', X + 1.0, 1.05, Z + 0.55);
	b.hot('Shop waste oil can', E - 0.8, 0.5, S - 5.5, 'B');
	b.hot('Electrical room panelboard', X + 9, 1.2, Z + 0.5, 'C');
	b.m.drives = [[(O + E) / 2, bays * bw / 2 - 2.2], [E + 5.2, 2.8]];
	b.m.base = {
		trade, desk: [deskAt[0], 0.76, deskAt[1]], face: 's', building: B, shop: [O, Z, E, S], office: [X, h + 2, O, S], parts: [X + 7.6, Z + 2.6, O, h], yard: [0, 0, W, Z], lane: [E, W],
		bays: Array.from({ length: bays }, (_, i) => [O + bw * (i + 0.5), S - 6.5]), front: D, tall,
	};
	write(b, id);
}

shop({ id: 'base_signals', trade: 'signals', name: 'City Traffic Signal Shop', sign: 'TRAFFIC DIVISION', sub: 'SIGNAL SHOP', bays: 3, staff: 4, door: 'white', outside: 'brick_tan', what: 'Where the city keeps its signal technicians: two bucket trucks, a test bench, and every part of a signal on a shelf.' });
shop({ id: 'base_dpw', trade: 'dpw', name: 'Public Works Yard', sign: 'PUBLIC WORKS', sub: 'CITY YARD', bays: 5, bw: 6.0, tall: 7.4, deep: 20, yard: 26, apron: 18, staff: 7, door: 'orange', outside: 'block', what: 'The yard the road crew and the refuse trucks go out from, with salt, signs and paint.' });
shop({ id: 'base_power', trade: 'power', name: 'Millrace Power Service Center', sign: 'MILLRACE POWER', sub: 'SERVICE CENTER', bays: 4, bw: 6.0, tall: 7.4, deep: 20, yard: 26, apron: 18, staff: 6, door: 'blue', outside: 'brick', what: 'The power company\'s line crews, with poles, transformers and wire in the yard behind.' });
shop({ id: 'base_water', trade: 'water', name: 'City Water Works', sign: 'WATER WORKS', sub: 'DISTRIBUTION', bays: 3, bw: 5.8, tall: 6.8, yard: 22, apron: 16, staff: 5, door: 'blue', outside: 'brick_brown', what: 'Pipe, valves and hydrants, and the crew that keeps the water on.' });
shop({ id: 'base_paving', trade: 'paving', name: 'Stonewick Paving', sign: 'STONEWICK', sub: 'PAVING CONTRACTORS', bays: 4, bw: 6.2, tall: 7.4, deep: 20, yard: 30, apron: 20, staff: 5, door: 'yellow', outside: 'metal', what: 'A paving contractor out among the factories: a mill, a paver, rollers and a row of dump trucks.' });
shop({ id: 'base_cell', trade: 'cell', name: 'Greywether Field Office', sign: 'GREYWETHER', sub: 'FIELD SERVICE', bays: 2, tall: 6.0, yard: 14, staff: 3, door: 'white', outside: 'precast', what: 'The cell carrier\'s field office: spare radios, cable, and a tower to train on.' });
shop({ id: 'base_tow', trade: 'tow', name: 'Hookstone Recovery', sign: 'HOOKSTONE', sub: 'TOWING AND RECOVERY', bays: 2, bw: 6.2, tall: 6.8, yard: 32, apron: 17, staff: 3, door: 'red', outside: 'block', what: 'A towing company on the police rotation: an office with an impound window, a bay for repairs and a fenced lot.' });
shop({ id: 'base_bus', trade: 'bus', name: 'Loomline Bus Garage', sign: 'LOOMLINE TRANSIT', sub: 'BUS GARAGE', bays: 4, bw: 6.2, tall: 7.4, deep: 22, yard: 34, apron: 24, staff: 6, door: 'blue', outside: 'metal', what: 'Where the city buses sleep: a row of coaches in the yard, a service bay, and the desk where drivers sign in.' });
