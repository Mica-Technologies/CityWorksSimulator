// The look of the desert Southwest: plastered houses behind block walls, strips of shops with their parking in front, tilt-up
// warehouses, hotels in towers, palms along the streets and scrub where nothing is watered. All names are made up.
import { PREFABS, HOMES } from './southwest_prefabs.mjs';
import { P } from '../prefabs.mjs';
import { stacks as pile, single } from '../containers.mjs';
import { faceNormal } from '../mesh.mjs';
import { add, mul, dist, right, clamp, lerp, smooth, noise, hash2 } from '../util.mjs';

const PLASTER = [[0.72, 0.60, 0.42], [0.62, 0.46, 0.30], [0.80, 0.74, 0.62], [0.52, 0.34, 0.22], [0.70, 0.52, 0.38], [0.46, 0.42, 0.31], [0.76, 0.67, 0.48], [0.56, 0.52, 0.45], [0.64, 0.40, 0.28], [0.82, 0.78, 0.70]];
const BLOCK = [[0.50, 0.43, 0.34], [0.46, 0.38, 0.30], [0.54, 0.48, 0.40]];
const SHOPS = ['Three Nopales Tacos', 'Dry Wash Laundry', 'Noonmark Dental', 'Bajada Tire', 'Crooked Fork Cafe', 'Clip and Cactus Barber', 'Blue Cupboard Pharmacy', 'Nightstem Florist', 'Bent Hinge Hardware', 'Ten Thorns Nails', 'Loose Spur Pawn', 'Bookworm Gulch', 'Kiln & Cinder Pizza', 'Tinaja Tea', 'Dry Reed Music', 'Saltbush Vet', 'Dizzy Dust Donuts', 'Eleven Spoons Diner', 'Far Mesa Optical', 'Sixpost Realty', 'Inkwell Lizard Tattoo', 'Smoketree Noodles', 'Slow Dune Yoga', 'Alkali Auto Glass', 'Three Wells Insurance', 'Warm Adobe Bakery', 'Long Ear Phones', 'Brickwren Credit'];
const BIG = ['Mesa Basket', 'Far Cairn Outfitters', 'Casa Verano Home', 'Sunfall Furniture', 'Wide Hat Market', 'Tin Burro Toys', 'Tres Pozos Foods', 'Gadget Arroyo'];
const RESORTS = ['THE LAST EMBER', 'PAPER COMET', 'THE TIN MOON', 'VELVET BURRO', 'THE LONG NOON', 'COPPER SPARROW', 'THE NINTH WAVELET', 'QUARTZ PARASOL', 'LANTERN & THIMBLE', 'HALF PAST GOLD', 'THE MARBLE LIZARD', 'TANGERINE HOUR'];
const MOTELS = ['Slow Lizard Motel', 'Half Cactus Motor Inn', 'Last Shade Motel', 'Ninth Lantern Lodge', 'Lost Thimble Motel'];
const TILE = [0.40, 0.165, 0.085], CREAM = [0.72, 0.66, 0.55], CONC = [0.47, 0.44, 0.39], DARK = [0.075, 0.07, 0.066], CAP = [0.50, 0.40, 0.29];
const PALMS = ['tree_palm_tall_a', 'tree_palm_tall_b', 'tree_palm_tall_a'], SHADE = ['tree_paloverde', 'tree_mesquite', 'tree_paloverde'], SCRAP = [10.5, 4.3, 4.6];
/** What grows in the yards behind the houses: figs and palms in the old city, a tall cottonwood here and there in the desert town. */
const YARDS = { urban: ['tree_fig', 'tree_fig', 'tree_palm_tall_b', 'tree_mesquite', 'tree_palm_small'], highway: ['tree_cottonwood', 'tree_mesquite', 'tree_cottonwood'] };
const FRONTS = { urban: ['tree_fig', 'tree_palm_small', 'tree_fig', 'tree_palm_tall_b', 'tree_fig'], highway: ['tree_mesquite', 'tree_paloverde', 'tree_cottonwood'] };
/** Lawn and gravel as land.gdshader has them, for a yard seen from far off. */
const LAWN = [0.075, 0.095, 0.034], STONE = [[0.255, 0.19, 0.12], [0.20, 0.18, 0.155], [0.245, 0.144, 0.098], [0.158, 0.111, 0.074]];
const CRANES = [[0.13, 0.30, 0.42], [0.52, 0.36, 0.08], [0.46, 0.46, 0.44], [0.13, 0.30, 0.42], [0.40, 0.13, 0.08]];

// -------------------------------------------------------------- what is added to the plain walls of a building
const face = (kit, pts, c, rough, out) => { const n = faceNormal(...pts), q = n[0] * out[0] + n[1] * out[1] + n[2] * out[2] < 0 ? [pts[0], pts[3], pts[2], pts[1]] : pts; kit.get('flat').quad(q[0], q[1], q[2], q[3], Array(4).fill([c[0], c[1]]), [c[2], rough]); };
/** A band along the top of the walls. A narrow one is not seen from far off. */
const coping = (kit, hw, hd, h, c = CAP, t = 0.12, high = 0.28) => { if (kit.far && high < 0.3) return; for (const [a, b, x, z] of [[-hw - t, -hd - t, hw + t, -hd + 0.3], [-hw - t, hd - 0.3, hw + t, hd + t], [-hw - t, -hd, -hw + 0.3, hd], [hw - 0.3, -hd, hw + t, hd]]) kit.b(a, h - high, b, x, h + 0.06, z, c, 0.85, ''); };
/** The covered walk along a strip of shops: posts, a deep edge and a lean-to of tiles over it. */
const arcade = (kit, hw, hd, tiles) => {
	const z = -hd - 2.7, n = Math.max(2, Math.round(hw * 2 / 6.8));
	kit.b(-hw, 3.55, z, hw, 4.15, z + 0.35, CREAM, 0.9, '');
	face(kit, [[-hw, 3.7, z], [hw, 3.7, z], [hw, 3.7, -hd], [-hw, 3.7, -hd]], [0.44, 0.40, 0.33], 0.95, [0, -1, 0]);
	if (tiles) { face(kit, [[-hw - 0.2, 4.1, z - 0.25], [hw + 0.2, 4.1, z - 0.25], [hw + 0.2, 5.15, -hd], [-hw - 0.2, 5.15, -hd]], TILE, 4.85, [0, 1, -1]); for (const s of [-1, 1]) face(kit, [[s * hw, 4.15, z], [s * hw, 5.15, -hd], [s * hw, 4.15, -hd], [s * hw, 4.15, -hd]], CREAM, 0.9, [s, 0, 0]); }
	else face(kit, [[-hw, 4.15, z], [hw, 4.15, z], [hw, 4.15, -hd], [-hw, 4.15, -hd]], [0.5, 0.47, 0.42], 0.95, [0, 1, 0]);
	for (let i = 0; i <= n; i++) { const x = lerp(-hw + 0.25, hw - 0.25, i / n); kit.b(x - 0.24, 0, z + 0.02, x + 0.24, 3.55, z + 0.44, CREAM, 0.9); kit.b(x - 0.31, 0, z - 0.05, x + 0.31, 0.75, z + 0.5, CAP, 0.9); }
	kit.b(-hw, -0.5, z - 0.5, hw, 0.02, -hd, CONC, 0.92);
};
/** A piece of the front that stands higher than the rest, under its own small roof. */
const turret = (kit, x, hd, h, w = 3, c = CREAM) => { kit.b(x - w, 0, -hd - 0.55, x + w, h, -hd + 2.2, c, 0.9, 'u'); const e = 0.45, t = h + w * 0.42, A = [x - w - e, h, -hd - 0.55 - e], B = [x + w + e, h, -hd - 0.55 - e], C = [x + w + e, h, -hd + 2.2 + e], D = [x - w - e, h, -hd + 2.2 + e], z = -hd + 0.82, L = [x - w * 0.55, t, z], M = [x + w * 0.55, t, z]; face(kit, [A, B, M, L], TILE, 4.85, [0, 1, -1]); face(kit, [C, D, L, M], TILE, 4.85, [0, 1, 1]); face(kit, [B, C, M, M], TILE, 4.85, [1, 1, 0]); face(kit, [D, A, L, L], TILE, 4.85, [-1, 1, 0]); face(kit, [A, B, C, D], CREAM, 0.9, [0, -1, 0]); };
/** Cloth over the windows of a front. */
const awnings = (kit, hw, hd, c, every = 3) => { const n = Math.floor(hw * 2 / every); for (let i = 0; i < n; i++) { const x = -hw + (hw * 2 / n) * (i + 0.5), w = every * 0.42; face(kit, [[x - w, 2.75, -hd - 1.1], [x + w, 2.75, -hd - 1.1], [x + w, 3.35, -hd], [x - w, 3.35, -hd]], c, 0.95, [0, 1, -1]); face(kit, [[x - w, 2.74, -hd - 1.1], [x + w, 2.74, -hd - 1.1], [x + w, 3.34, -hd], [x - w, 3.34, -hd]], c.map((v) => v * 0.6), 0.95, [0, -1, 1]); kit.b(x - w, 2.55, -hd - 1.12, x + w, 2.76, -hd - 1.09, c, 0.95, ''); } };
/** The open walk past the rooms of a motel's upper floor: from far off only its two decks. */
const gallery = (kit, hw, hd, h) => { const z = -hd - 1.7; for (const y of [2.95, h - 0.05]) kit.b(-hw, y - 0.16, z, hw, y, -hd, y > 4 ? [0.55, 0.5, 0.42] : CONC, 0.9, ''); if (kit.far) return; kit.b(-hw, 3.9, z, hw, 3.97, z + 0.05, DARK, 0.5, ''); for (let x = -hw + 0.1; x <= hw; x += 4.2) kit.b(x - 0.06, 0, z, x + 0.06, h - 0.2, z + 0.12, DARK, 0.5); for (let x = -hw + 0.3; x < hw; x += 0.7) kit.b(x, 2.95, z + 0.01, x + 0.03, 3.9, z + 0.04, DARK, 0.5, 'tu'); for (const s of [-1, 1]) for (let i = 0; i < 7; i++) kit.b(s * (hw + 0.6) - 0.6, i * 0.42, z + 0.2 + (6 - i) * 0.5 - 2.6, s * (hw + 0.6) + 0.6, i * 0.42 + 0.1, z + 0.75 + (6 - i) * 0.5 - 2.6, CONC, 0.9, ''); };
/** The deep roof before the doors of a large hotel. */
const porte = (kit, hd, w, c) => { kit.b(-w, 6.2, -hd - 17, w, 7.4, -hd + 0.5, c, 0.7, ''); kit.b(-w - 0.3, 7.4, -hd - 17.3, w + 0.3, 7.65, -hd + 0.5, [0.60, 0.44, 0.20], 0.4, ''); for (const x of [-w + 1.2, w - 1.2]) for (const z of [-hd - 15.6, -hd - 8]) kit.b(x - 0.7, 0, z - 0.7, x + 0.7, 6.2, z + 0.7, [0.52, 0.45, 0.36], 0.8); };

// -------------------------------------------------------------- the lots along one side of a street
/** H is what build.mjs lends: its random numbers, the test for free ground, and the ways to put things up. */
function lots(H, e, side, start, stop) {
	const { R, lot, put } = H, big = ['major', 'minor', 'main', 'core'].includes(e.cls);
	let s = start + 1;
	while (s < stop) {
		const p = e.path.at(clamp(s, 0, e.len)), d = e.path.dir(s), out = mul(right(d), side), f = mul(out, -1), walk = H.width(e, s, side) + e.sec.verge + e.sec.walk;
		/** A place `o` behind the sidewalk and `along` the street from here. */
		const at = (o, along = 0) => add(add(p, mul(out, walk + o)), mul(d, along));
		/** The height of the ground there: from the sidewalk it falls away over the first meters (sideStrips in build.mjs). */
		const over = (v) => {
			const o = Math.max(0, (v[0] - p[0]) * out[0] + (v[1] - p[1]) * out[1] - walk), y = H.roadY(v), land = H.lieY(v) - y;
			// By a lot that was made level, or a railroad, the land is not at the height of the street.
			return y + Math.max(land, land * Math.min(1, o / 5.5) + Math.max(0, 0.18 - 0.038 * o));
		};
		const L = H.land(at(12, 6)), q = { H, L, e, s, side, start, stop, at, f, d, out, walk, over };
		if (L === 'suburb' && big) s += barrier(q);
		else if (L === 'suburb') s += home(q, ['house_tile_a', 'house_tile_b', 'house_tile_c', 'house_tile_a', 'house_desert_b'], 6.5, true);
		else if (L === 'urban' && !big) s += R() < 0.13 ? home(q, ['house_flats_a', 'house_flats_b'], 4.5, false) : home(q, ['house_bungalow_c', 'house_bungalow_a', 'house_bungalow_d', 'house_bungalow_c', 'house_bungalow_b'], 5.5, false);
		else if (L === 'urban' || L === 'retail') s += strip(q, L === 'retail');
		else if (L === 'downtown') s += block(q, false);
		else if (L === 'highway') s += big ? (R() < 0.34 ? motel(q) : block(q, true)) : home(q, ['house_desert_d', 'house_mobile', 'house_desert_e', 'house_desert_d', 'house_desert_c', 'house_desert_a'], 9, false);
		else if (L === 'office') s += offices(q);
		else if (L === 'industrial') s += shed(q, false);
		else if (L === 'port') s += R() < 0.45 ? shed(q, true) : stacks(q);
		else if (L === 'resort') s += resort(q);
		else if (R() > 0.2) s += R.range(30, 80);
		else s += home(q, ['house_mobile', 'house_desert_a', 'house_desert_c'], 24, false) + R.range(30, 90);
	}
	void lot; void put;
}
/** The drive to a lot is `x` along it: whether that keeps off the signs at the corners. */
const canDrive = ({ H, e, s }, x, hw) => H.clearOfSigns(e, s + x, hw, 6);
const clearOf = ({ H, f, at, s, stop }, hw, o, hd, slack = 5) => { const m = at(o + hd, hw); return s + hw * 2 < stop + slack && H.lot(m, f, hw - 0.3, hd - 0.4) ? m : null; };
/** Gravel, colored stone or a small lawn on one piece of ground. `lawn` is the chance of grass. */
const yard = (q, m, hw, hd, lawn, tone = q.H.R()) => q.H.patch(m, q.f, hw, hd, 'grass', 0.03, q.H.R() < lawn ? -1 : tone, q.over, 0);
/** Low plants in a strip. */
const planting = (H, q, o, along) => { const p = q.at(o, along), k = H.R(); if (H.paved(p)) return; H.put(k < 0.42 ? 'agave' : k < 0.8 ? 'bush' : 'scrub_rocks', p, q.over(p) - 0.03, [Math.cos(k * 40), Math.sin(k * 40)], H.R.range(0.7, 1.25), H.R.pick([[0.9, 0.95, 0.85], [1.15, 1.0, 0.7], [0.8, 0.95, 0.95]])); };
/** A wall of blocks from a to b, in pieces that step with the ground. It is put up once the signs stand: see build.mjs. */
function wall(H, a, b, h, c) {
	const L = dist(a, b), n = Math.max(1, Math.round(L / 6)), d = mul(add(b, mul(a, -1)), 1 / (L || 1));
	for (let i = 0; i < n; i++) {
		const m = add(a, mul(d, (i + 0.5) * L / n)), y = Math.max(H.landY(...m), H.roadY(m)) - 0.02;
		H.walls.push({ m, y, f: right(d), w: L / n + 0.12, h, c });
	}
}
/** A large street past a suburb: the houses turn their backs to it, behind a wall and a planted strip. */
function barrier(q) {
	// Farther back where the street begins to widen for a lane that turns.
	const { H, f, side, e, s } = q, step = 12, more = Math.max(0, H.width(e, Math.min(s + step, e.len), side) - H.width(e, s, side)), at = (o, along) => q.at(o + more, along), m = at(5, step / 2);
	// The first meters behind the sidewalk are the street's already.
	if (s + step > q.stop + 4 || !H.lot(m, f, step / 2 - 0.4, 0.9)) return 4;
	H.lot(m, f, step / 2, 1, true);
	wall(H, at(4.6, 0), at(4.6, step), 2.7, BLOCK[Math.floor(hash2(e.name.length, side, 3) * 3)]);
	for (let k = 0; k < 5; k++) planting(H, q, more + H.R.range(0.9, 4.0), H.R.range(0.5, step - 0.5));
	if (H.R() < 0.45) H.tree(at(2.4, H.R.range(2, step - 2)), SHADE);
	return step;
}
/** A house on its lot: walls round the yard behind, gravel before it, a drive and what stands about. */
function home(q, kinds, set, walled) {
	const { H, e, s, side, stop, at, f, d, walk } = q, { R, lot, put } = H, kind = R.pick(kinds), [hw, hd, shift, eaves] = HOMES[kind];
	const garage = kind.startsWith('house_tile'), flats = kind.startsWith('house_flats'), carport = kind.startsWith('house_desert'), W = hw + (garage ? 1.3 : flats || carport ? 1.0 : 2.4), yardD = walled ? 8 : 5;
	if (s + W * 2 > stop + 6) return 5;
	const m = at(set + hd, W + (garage || flats || carport ? 0 : -1.3));
	if (!lot(m, f, hw + 0.3, hd)) return 5;
	const whole = lot(at(set + hd + yardD / 2, W), f, W - 0.4, hd + yardD / 2);
	lot(m, f, hw + 0.4, hd, true);
	const c = add(m, mul(right(f), -shift)), y = Math.max(...[[-1, -1], [1, 1], [1, -1], [-1, 1]].map(([a, b]) => H.roadY(add(add(m, mul(right(f), a * hw)), mul(f, b * hd))))) + 0.02, color = R.pick(PLASTER);
	put(kind, c, y, f, 1, color);
	H.houses.push({ p: c, a: add(add(m, mul(f, hd - 0.6)), mul(right(f), hw * 0.55)), y: y + eaves });
	H.box(m, y + eaves / 2 - 0.4, f, hw - 0.4, eaves / 2 + 0.6, hd - 1.2);
	farHouse(H.chunkAt(m).far, m, f, hw - 0.6, hd - 1.2, y, HOMES[kind], color);
	// The drive stays clear of the place for a STOP sign: to the garage, under the flats or the carport, or past the side of the house.
	const x = garage ? (kind.endsWith('b') ? 2.5 : -2.5) : flats ? 0 : carport ? 5.8 : hw + 1.6, wide = garage ? 2.6 : flats ? 5.6 : 1.7, long = set + (garage ? 0.5 : flats ? 5.2 : 6), ds = s + W + side * x - (garage || flats || carport ? 0 : 1.3), reach = wide + 0.3;
	const dm = add(add(e.path.at(ds), [0, 0]), mul(q.out, walk + long / 2));
	if (ds - reach > Math.max(q.start - 1.5, (e.ends[0].stop || 0) + 1.4) && ds + reach < Math.min(stop + 1.5, e.len - (e.ends[1].stop || 0) - 1.4)) {
		H.patch(dm, f, wide, long / 2, flats ? 'asphalt' : 'concrete', 0.05, R.range(0.3, 0.9), q.over);
		lot(dm, f, wide, long / 2, true);
		H.driveway(e, ds, side, wide + 0.3, walk + 0.3, 'concrete');
		for (const o of flats ? [-4, -1.3, 1.4, 4.1] : garage ? [-1.3, 1.3] : [0]) if (R() < 0.45) H.car(add(add(dm, mul(d, o)), mul(f, R.range(-0.8, 0.2))), R() < 0.7 ? mul(f, -1) : f, q.over);
	}
	// Gravel in one color to a lot; here and there somebody still waters a lawn.
	if (set < 12) {
		// In the old city most people water; in the desert town next to nobody, and the stones are darker.
		const water = q.L === 'urban' ? 0.72 : q.L === 'highway' ? 0.06 : walled ? 0.25 : 0.35, tone = q.L === 'highway' ? R.range(0.56, 1) : R(), ym = at(set / 2 + 0.3, W);
		yard(q, ym, W, set / 2 - 0.2, 0, tone);
		// Beside the drive, not under it: blades of grass would come up through the slab.
		const from = side * x > 0 ? 0 : W + side * x + wide + 0.2, to = side * x > 0 ? W + side * x - wide - 0.2 : W * 2;
		if (!flats && to - from > 3 && R() < water) { const g = at(set / 2 + 0.3, (from + to) / 2); H.patch(g, f, (to - from) / 2 - 0.1, set / 2 - 0.4, 'grass', 0.045, -1, q.over, 0); farYard(H, g, f, (to - from) / 2 - 0.1, set / 2 - 0.4, LAWN); }
		else farYard(H, ym, f, W, set / 2 - 0.2, STONE[tone < 0.3 ? 0 : tone < 0.55 ? 1 : tone < 0.8 ? 2 : 3]);
	}
	if (whole) {
		lot(at(set + hd + yardD / 2, W), f, W - 0.3, hd + yardD / 2 - 0.3, true);
		const back = set + hd * 2 + yardD - 0.6, b = R.pick(BLOCK);
		if (walled || R() < 0.4) { wall(H, at(back, 0), at(back, W * 2), 1.85, b); wall(H, at(set + hd, 0), at(back, 0), 1.85, b); wall(H, at(set + hd, W * 2), at(back, W * 2), 1.85, b); }
		if (walled && R() < 0.22) pool(H, at(set + hd * 2 + yardD * 0.45, W + R.range(-2, 2)), f, y);
		else if (R() < (q.L === 'urban' ? 0.8 : q.L === 'highway' ? 0.4 : 0.6)) H.tree(at(set + hd * 2 + yardD * 0.55, R.range(3, W * 2 - 3)), YARDS[q.L] || [...SHADE, 'tree_palm_small', 'tree_palm_tall_b']);
	}
	const n = set > 12 ? 9 : 5;
	for (let k = 0; k < n; k++) planting(H, q, R.range(0.8, set - 0.8), W + (R() < 0.5 ? -1 : 1) * R.range(0.3, 1) * W - (x > 0 ? side * 2 : -side * 2));
	if (R() < (q.L === 'urban' ? 0.75 : q.L === 'highway' ? 0.25 : 0.45)) { const t = at(R.range(2, set - 1.5), W - side * Math.sign(x) * R.range(2.5, W - 1.5)); if (lot(t, f, 1.1, 1.1)) H.tree(t, FRONTS[q.L] || ['tree_palm_small', 'tree_paloverde', 'tree_palm_small', 'tree_mesquite', 'tree_palm_date']); }
	if (R() < 0.5) { const t = add(c, add(mul(right(f), (hw - 0.1) * (x > 0 ? -1 : 1)), mul(f, hd - 3.4))); put('cart', t, y, f, 1, R.pick([[0.05, 0.10, 0.17], [0.07, 0.15, 0.08], [0.09, 0.09, 0.10]])); }
	if (R() < 0.3 && set < 12) {
		// Behind the kerb, also where there is no verge, by the street as it runs at that end of the lot.
		const ms = clamp(Math.min(s + W * 2 - 0.3, stop), 0, e.len);
		const p = e.path.offset(ms, side * (H.width(e, ms, side) + Math.max(0.35, e.sec.verge - 0.55)));
		put('mailbox', p, H.roadY(at(0, W * 2)) + H.KERB, f);
		H.mail.push({ e, side, s: ms, from: s, to: Math.min(s + W * 2 + 2, stop), p, y: (v) => H.roadY(v) + (e.rural ? 0 : H.KERB) });
	}
	return W * 2 + 0.1 + (walled ? 0 : set > 12 ? 14 : R.range(0, 2));
}
/** A swimming pool with its edge of pale stone. */
function pool(H, m, f, y) {
	const kit = new P(), h = y + 0.05;
	kit.b(-3.3, -0.4, -2.1, 3.3, 0, 2.1, [0.58, 0.54, 0.46], 0.9); kit.b(-2.7, -0.3, -1.5, 2.7, 0.015, 1.5, [0.05, 0.30, 0.36], 0.08);
	H.stamp(H.chunkAt(m).kit, kit, m, h, f);
}
/** Shops side by side under one covered walk, or one large store, behind their parking. */
function strip(q, wide) {
	const { H, e, s, side, at, f, walk } = q, { R } = H, large = wide && R() < 0.4, hw = large ? R.range(24, 36) : R.range(12, wide ? 27 : 18), hd = large ? R.range(15, 22) : R.range(6.5, 8.5), front = large ? 40 : wide ? 27 : 19;
	const m = canDrive(q, hw, 3.8) && clearOf(q, hw, front, hd);
	if (!m) return 6;
	H.lot(m, f, hw, hd, true);
	const h = large ? R.range(7.5, 9.5) : 6.1, shop = R.pick(large ? BIG : SHOPS), top = H.building(m, f, hw, hd, h, large ? 10 : 8, large ? { name: shop, sign: h - 1.5 } : {}), tiles = R() < 0.6;
	// Said once: the shape is made twice, near and for far off.
	const corner = !large && R() < 0.5;
	H.dress(m, f, top, (k) => { if (large) { coping(k, hw, hd, h); for (const x of [-7.5, 7.5]) k.b(x - 0.7, 0, -hd - 0.8, x + 0.7, h + 0.5, -hd, CAP, 0.9, 'u'); k.b(-8.2, 4.0, -hd - 3.2, 8.2, 4.5, -hd, CREAM, 0.9, ''); } else { arcade(k, hw, hd, tiles); coping(k, hw, hd, h); turret(k, corner ? -hw + 3.2 : 0, hd, 7.4); if (hw > 20) turret(k, hw - 3.2, hd, 7.4); } }, true);
	if (!large) for (let x = -hw + 4; x < hw - 3; x += 7.6) H.sign(x === -hw + 4 ? shop : R.pick(SHOPS), m, f, x + 1, top + 5.62, hd + 0.62, 6.4, { ink: 1 });
	// It begins where the ground has come down to the level of the lots.
	if (H.carPark(at((front + 3.6) / 2, hw), f, hw + 2, (front - 6) / 2)) H.driveway(e, s + hw, side, 3.8, walk + 5.2, 'asphalt');
	yard(q, at(1.15, hw), hw, 1.05, 0, 0.2);
	for (let x = 4; x < hw * 2 - 2; x += R.range(7, 11)) if (Math.abs(x - hw) > 6) {
		// The street may be wider at this end of the lot than where the lot begins.
		const more = Math.max(0, H.width(e, clamp(s + x, 0, e.len), side) - H.width(e, s, side));
		if (R() < 0.55) H.tree(at(1.2 + more, x), PALMS); else planting(H, q, 1.1 + more, x);
	}
	if (H.backLot(q, hw * 2 + 5.4, front + hd * 2, shop)) return hw * 2 + 9 + R.range(6, 14);
	// Behind the shops, unless an alley runs there.
	const bin = at(front + hd * 2 + 1.1, hw * 1.6);
	if (R() < 0.5 && !H.paved(bin)) H.put('dumpster', bin, H.roadY(bin), mul(f, -1), 1, [0.10, 0.16, 0.12]);
	return hw * 2 + R.range(6, 14);
}
/** Buildings wall to wall at the sidewalk: a city's middle, or the few blocks that a highway town calls downtown. */
function block(q, small) {
	const { H, at, f } = q, { R } = H, hw = small ? R.range(4.5, 9) : R.range(7, 14), hd = small ? R.range(8, 12) : R.range(10, 14), m = clearOf(q, hw, 0.6, hd, 6);
	if (!m) return 4;
	H.lot(m, f, hw, hd, true);
	const close = small ? 0 : 1 - smooth(80, 700, Math.hypot(...m)), floors = small ? (R() < 0.3 ? 2 : 1) : Math.max(1, Math.round(R.range(1.4, 4) + close * R.range(0, 3) + (R() < 0.16 * close ? R.range(5, 10) : 0)));
	const h = small && floors === 1 ? R.range(4.6, 5.8) : floors * 3.5 + 1.2, style = floors > 5 ? 11 : 7, top = H.building(m, f, hw, hd, h, style, { name: R() < 0.72 ? R.pick(SHOPS) : null, sign: floors > 1 ? 3.7 : 4.0 }), way = R();
	H.dress(m, f, top, (k) => { coping(k, hw, hd, h, R.pick([CAP, TILE, CREAM])); if (small && way < 0.5) { k.b(-hw + 0.1, 3.05, -hd - 1.9, hw - 0.1, 3.2, -hd, [0.33, 0.22, 0.14], 0.9, ''); k.b(-hw + 0.1, 2.9, -hd - 1.95, hw - 0.1, 3.25, -hd - 1.85, [0.27, 0.17, 0.11], 0.9, ''); } else if (way < 0.72) awnings(k, hw, hd, R.pick([[0.40, 0.12, 0.08], [0.10, 0.27, 0.29], [0.55, 0.40, 0.16], [0.14, 0.24, 0.14]])); if (style === 7 && floors > 1 && way > 0.8) turret(k, 0, hd, h + 1.2, 2.2, CREAM); });
	return hw * 2 + (R() < (small ? 0.2 : 0.08) ? 5 : 0.02);
}
/** Rooms on two floors round their parking, with a sign to be seen from the road. */
function motel(q) {
	const { H, e, s, side, at, f, d, walk } = q, { R } = H, hw = R.range(17, 23), hd = 4, front = 25;
	const m = at(front + hd, hw + 2);
	if (s + hw * 2 + 4 > q.stop + 4 || !canDrive(q, hw + 7, 3.6) || !H.lot(at((front + hd * 2) / 2 + 2.2, hw + 2), f, hw + 1.5, (front + hd * 2) / 2 - 2.2)) return 5;
	H.lot(m, f, hw, hd, true);
	const h = 6.1, top = H.building(m, f, hw, hd, h, 14, {}), kit = (n) => (k) => { gallery(k, n, hd, h); coping(k, n, hd, h, TILE); };
	H.dress(m, f, top, kit(hw), true);
	// The wing toward the street, and the office at its end.
	const g = mul(d, 1), wm = at(front - 7.6, 4 + 0.5), wh = 6.4;
	H.lot(wm, g, wh, hd, true);
	H.dress(wm, g, H.building(wm, g, wh, hd, h, 14, {}), kit(wh), true);
	const om = at(5, 5), ot = H.building(om, f, 4.4, 3.6, 3.7, 7, { name: null });
	H.lot(om, f, 4.4, 3.6, true);
	H.dress(om, f, ot, (k) => { coping(k, 4.4, 3.6, 3.7, TILE); k.b(-4.6, 2.75, -5.6, 4.6, 2.95, -3.6, CREAM, 0.9, ''); });
	// The street may be wider at this end of the lot than where the lot begins.
	const x = hw * 2 - 1, sm = at(1.6 + Math.max(0, H.width(e, clamp(s + x, 0, e.len), side) - H.width(e, s, side)), x);
	const name = R.pick(MOTELS);
	H.put('pylon', sm, q.over(sm), mul(d, -1));
	for (const w of [1, -1]) H.sign(name, sm, mul(d, w), 0, q.over(sm) + 7.3, 0.34, 5.6, { h: 0.85 });
	if (H.carPark(at(13.5, hw + 7), f, hw - 8, 8)) H.driveway(e, s + hw + 7, side, 3.6, walk + 5.6, 'asphalt');
	for (let k = 0; k < 6; k++) planting(H, q, R.range(0.8, 2.4), R.range(10, hw * 2));
	for (const x of [hw * 0.75, hw * 1.4]) H.tree(at(2.2, x), ['tree_palm_small', 'tree_palm_tall_b', 'tree_palm_date']);
	return hw * 2 + 8;
}
/** Offices of a few floors on watered ground. */
function offices(q) {
	const { H, e, s, side, at, f, walk } = q, { R } = H, hw = R.range(17, 28), hd = R.range(9, 13), m = canDrive(q, hw * 2 + 3.4, 3.2) && s + hw * 2 + 7 < q.stop - 3 ? clearOf(q, hw, 14, hd) : null;
	if (!m) return 7;
	H.lot(m, f, hw, hd, true);
	const h = R.int(3, 7) * 3.7 + 1, top = H.building(m, f, hw, hd, h, 11, {});
	H.dress(m, f, top, (k) => { coping(k, hw, hd, h, CREAM, 0.35, 0.5); k.b(-4.5, 3.9, -hd - 3.6, 4.5, 4.3, -hd, CREAM, 0.8, ''); for (const x of [-4, 4]) k.b(x - 0.2, 0, -hd - 3.4, x + 0.2, 3.9, -hd - 3, CREAM, 0.8); });
	yard(q, at(6.4, hw), hw - 0.5, 5.8, 1);
	for (let x = 3; x < hw * 2; x += 8.5) H.tree(at(3.2, x), ['tree_palm_date']);
	if (H.carPark(at(14 + hd * 2 + 11, hw), f, hw, 9)) void 0;
	H.driveway(e, s + hw * 2 + 3.4, side, 3.2, walk + 0.4, 'asphalt');
	H.patch(at(9 + hd, hw * 2 + 3.4), f, 3, 9 + hd, 'asphalt', 0.045, 0.5, q.over); H.lot(at(9 + hd, hw * 2 + 3.4), f, 3, 9 + hd, true);
	return hw * 2 + 8;
}
/** A warehouse of concrete panels with its loading doors to the street. */
function shed(q, port) {
	const { H, e, s, side, at, f, walk } = q, { R } = H, hw = port ? R.range(28, 48) : R.range(17, 34), hd = R.range(14, port ? 26 : 22), front = 24, m = canDrive(q, hw * 0.6, 5) && clearOf(q, hw, front, hd);
	if (!m) return 8;
	H.lot(m, f, hw, hd, true);
	const h = R.range(8, port ? 13 : 10.5), top = H.building(m, f, hw, hd, h, 9, {});
	H.dress(m, f, top, (k) => { coping(k, hw, hd, h, [0.44, 0.42, 0.38], 0.05, 0.1); const x = hw - 6; k.b(x - 5, 0, -hd - 0.5, x + 5, 4.4, -hd, [0.50, 0.45, 0.37], 0.9); for (let i = 0; i < 3; i++) k.b(x - 4.6 + i * 3.1, 0.7, -hd - 0.54, x - 1.9 + i * 3.1, 3.5, -hd - 0.5, [0.05, 0.07, 0.08], 0.08); k.b(x - 5.2, 4.4, -hd - 1.6, x + 5.2, 4.65, -hd, CAP, 0.8, ''); });
	const pm = at(front / 2 - 0.2, hw);
	if (H.lot(pm, f, hw, front / 2 - 1.6)) {
		H.lot(pm, f, hw, front / 2 - 1.6, true);
		H.patch(pm, f, hw, front / 2 - 1.2, 'concrete', 0.04, 0.3, q.over);
		H.driveway(e, s + hw * 0.6, side, 5, walk + 1.2, 'concrete');
		for (let x = 5; x < hw * 1.3; x += 5.4) if (R() < 0.35) { const c = at(front - 7.2, x); R(); single(H, c, mul(f, -1), H.roadY(c) + 0.05, hash2(Math.round(c[0]), Math.round(c[1]), 9) < 0.7); }
		for (let k = 0; k < 4; k++) if (R() < 0.6) H.car(at(front - 5, hw * 1.45 + k * 3), f, q.over);
	}
	for (let x = 3; x < hw * 2; x += R.range(9, 18)) if (Math.abs(x - hw * 0.6) > 8) planting(H, q, 0.7, x);
	return hw * 2 + R.range(9, 18);
}
/** Draws the dice for what they were once drawn for, so that all that comes after stays where it is. */
const toss = (R, n) => { for (let i = 0; i < n; i++) R(); };
/** Shipping boxes in stacks behind a fence, with a gantry over them. */
function stacks(q) {
	const { H, e, s, side, at, f, d, walk } = q, { R } = H, cols = R.int(2, 4), hw = cols * 6.6 + 4, hd = 24, m = canDrive(q, hw, 5) && clearOf(q, hw, 5, hd);
	if (!m) return 8;
	H.lot(m, f, hw, hd, true);
	H.patch(m, f, hw, hd, 'asphalt', 0.045, 0.75);
	H.driveway(e, s + hw, side, 5, walk + 5.2, 'asphalt');
	const place = (c, r) => (r % 6 === 5 ? null : at(5 + 4 + r * 3.4, 4 + 6.6 + c * 13.2)), many = (c, r) => { const n = Math.round(clamp(noise(c * 0.9 + m[0], r / 3 + m[1], 8) * 6 - 0.8, 0, 4)); if (n) toss(R, n + 1); return n; };
	pile(H, cols, 12, place, many, right(f));
	const g = at(26, hw + R.range(-6, 6));
	if (R() < 0.6) H.put('crane_yard', g, H.roadY(g), d, 1, R.pick(CRANES));
	for (const [a, b] of [[at(3.6, 0.3), at(3.6, hw - 6)], [at(3.6, hw + 6), at(3.6, hw * 2 - 0.3)]]) wall(H, a, b, 2.2, BLOCK[2]);
	return hw * 2 + 8;
}
/** Hotels take the names in turn, so that no two of the same stand side by side. */
let hotels = 0;
/** One hotel to a block: a low hall with a deep roof before its doors, a tower over it, parking decks behind, palms and lawns. */
function resort(q) {
	const { H, e, s, side, at, f, d, walk } = q, { R } = H, room = q.stop - s;
	for (const hw of [72, 58, 44]) {
		const deep = 46, m = at(4 + deep, hw + 1);
		if (hw * 2 + 2 > room + 4 || !canDrive(q, hw - 19, 3.8) || !canDrive(q, hw + 21, 3.8) || !H.lot(m, f, hw - 0.5, deep - 0.5)) continue;
		H.lot(m, f, hw, deep, true);
		const tone = hash2(Math.round(m[0]), Math.round(m[1]), 5), h = Math.round(R.range(15, 27)) * 3.3 + 1.6, pd = 17, pm = at(34 + pd, hw + 1), ph = 10.5, name = RESORTS[hotels++ % RESORTS.length], lit = [0.60, 0.44, 0.20];
		const top = H.building(pm, f, hw - 5, pd, ph, 10, { key: tone });
		H.dress(pm, f, top, (k) => { coping(k, hw - 5, pd, ph, lit, 0.2, 0.7); porte(k, pd, 13, CREAM); k.b(-15, 0, -pd - 0.25, 15, 6.2, -pd, [0.05, 0.07, 0.08], 0.08); for (let x = -15; x <= 15; x += 3) k.b(x - 0.12, 0, -pd - 0.45, x + 0.12, 6.2, -pd, lit, 0.4); }, true);
		// The tower: one slab, two of different height, or three wings that meet.
		const way = Math.floor(tone * 3), tm = at(34 + pd + 6, hw + 1), tall = (c, g, w, t, high, more = {}) => { const y = H.building(c, g, w, t, high, 12, { key: tone, ...more }); H.dress(c, g, y, (k) => { coping(k, w, t, high, lit, 0.5, 1.4); }, true); return y; };
		if (way === 0) tall(tm, f, hw * 0.68, 8.5, h);
		else if (way === 1) { tall(at(34 + pd + 4, hw * 0.62), f, hw * 0.40, 8.5, h); tall(at(34 + pd + 9, hw * 1.42), f, hw * 0.36, 8.5, h * 0.72); }
		else for (let i = 0; i < 3; i++) { const a = (i / 3) * Math.PI * 2, g = [f[0] * Math.cos(a) - f[1] * Math.sin(a), f[0] * Math.sin(a) + f[1] * Math.cos(a)], w = hw * 0.26; tall(add(tm, mul(right(g), w * 0.86)), g, w, 7.5, h); }
		const face_ = way === 0 ? [tm, 8.5] : way === 1 ? [at(34 + pd + 4, hw * 0.62), 8.5] : [tm, 7.5], sz = clamp(hw * 0.9 / name.length, 2.2, 5);
		H.sign(name, face_[0], f, 0, top + h - sz * 0.9 - 1.8, face_[1] + 0.35, hw * (way ? 0.7 : 1.2), { h: sz });
		const gm = at(34 + pd * 2 + 1 + 6, hw * 1.5);
		H.building(gm, f, hw * 0.42, 6.6, 12.6, 13, {});
		// Before it: the loop to the doors, lawns, two rows of palms.
		H.patch(at(15, hw + 1), f, 24, 6.2, 'asphalt', 0.05, 0.25, q.over);
		for (const x of [-20, 20]) { H.patch(at(5, hw + 1 + x), f, 3.6, 5, 'asphalt', 0.05, 0.25, q.over); H.driveway(e, s + hw + 1 + x, side, 3.8, walk + 0.4, 'asphalt'); }
		for (const x of [-1, 1]) { const w = (hw - 25) / 2; if (w > 3) { H.patch(at(12.5, hw + 1 + x * (24.5 + w)), f, w, 11.5, 'grass', 0.045, -1, q.over, 0); for (let k = 0; k < 9; k++) planting(H, q, R.range(24.5, 31), hw + 1 + x * R.range(20, hw - 5)); } }
		H.patch(at(5, hw + 1), f, 15.8, 4.6, 'grass', 0.045, -1, q.over, 0);
		for (let x = 5; x < hw * 2; x += 12) for (const o of [2.6, 23]) if (Math.abs(Math.abs(x - hw - 1) - 20) > 5 && (o < 10 || Math.abs(x - hw - 1) > 26)) H.tree(at(o, x), ['tree_palm_date'], undefined, 0.12);
		for (let k = 0; k < 7; k++) if (R() < 0.6) H.car(at(15 + R.pick([-3.6, 3.6]), hw - 17 + k * 6), mul(d, R() < 0.5 ? 1 : -1), q.over);
		return hw * 2 + 6;
	}
	return strip(q, true);
}

// -------------------------------------------------------------- inside large blocks
/** What may stand on ground no street reaches, by the kind of land: half its size, how often, and how it is put up. The largest that fits comes first. */
const FILL = {
	resort: [[46, 40, 0.8, hall], [40, 28, 0.9, wing], [36, 24, 0.7, decks], [32, 26, 0.75, garden], [24, 15, 0.45, parked]],
	port: [[58, 34, 0.6, field], [44, 24, 0.45, plainShed], [30, 30, 0.4, tanks], [30, 20, 0.6, plainShed], [20, 20, 0.7, field], [24, 15, 0.4, parked]],
	industrial: [[36, 22, 0.7, plainShed], [30, 30, 0.35, tanks], [24, 16, 0.75, plainShed], [24, 15, 0.7, parked], [16, 9, 0.6, parked]],
	retail: [[44, 30, 0.6, store], [44, 28, 0.9, parked], [24, 15, 0.8, parked]],
	office: [[24, 11, 0.7, tallOffice], [40, 21, 0.8, parked], [24, 15, 0.8, parked], [12, 12, 0.7, grove]],
	urban: [[17, 13, 0.5, courts], [10, 9, 0.85, backyard]],
	downtown: [[24, 11, 0.4, decks], [24, 15, 0.8, parked], [14, 9, 0.8, parked]],
};
const around = (H, m, f) => ({ H, f, at: (a, b) => add(add(m, mul(right(f), a)), mul(f, b)) });
function hall(H, m, f) {
	const { R } = H, h = R.range(22, 30), top = H.building(m, f, 42, 34, h, 10, { key: 0.8 }), lit = [0.60, 0.44, 0.20];
	// A round roof over a square hall, and a lit canopy along the front.
	H.dress(m, f, top, (k) => { coping(k, 42, 34, h, lit, 0.4, 1.2); const n = 12, y = (i) => h + Math.sin(i / n * Math.PI) * 9, x = (i) => -Math.cos(i / n * Math.PI) * 41; for (let i = 0; i < n; i++) { face(k, [[x(i), y(i), -33], [x(i + 1), y(i + 1), -33], [x(i + 1), y(i + 1), 33], [x(i), y(i), 33]], [0.50, 0.50, 0.48], 0.45, [0, 1, 0]); for (const s of [-1, 1]) face(k, [[x(i), h - 0.6, s * 33], [x(i + 1), h - 0.6, s * 33], [x(i + 1), y(i + 1), s * 33], [x(i), y(i), s * 33]], CREAM, 0.8, [0, 0, s]); } k.b(-26, 5.2, -40, 26, 6.4, -33.8, lit, 0.5, ''); for (let i = -24; i <= 24; i += 8) k.b(i - 0.5, 0, -39.4, i + 0.5, 5.2, -38.4, CREAM, 0.8); }, true);
}
function wing(H, m, f) {
	const { R } = H, key = R(), low = H.building(m, f, 38, 20, 7.6, 10, { key }), h = R.int(8, 19) * 3.3 + 1.6, lit = [0.60, 0.44, 0.20];
	H.dress(m, f, low, (k) => coping(k, 38, 20, 7.6, lit, 0.2, 0.6));
	H.dress(m, f, H.building(m, f, R.range(22, 34), 8.5, h, 12, { key }), (k) => coping(k, 22, 8.5, h, lit, 0.3, 1.2), true);
	const q = around(H, m, f); for (let x = -36; x <= 36; x += 9) H.tree(q.at(x, 24), ['tree_palm_date'], undefined, 0.12);
}
function decks(H, m, f, hw, hd) { const h = H.R.int(3, 6) * 3.15 + 1; H.building(m, f, hw - 1.5, hd - 1.5, h, 13, {}); }
/** Water to swim in, lawns, palms and rows of little shades. */
function garden(H, m, f, hw, hd) {
	const { R } = H, q = around(H, m, f), y = H.roadY(m) + 0.06;
	H.patch(m, f, hw, hd, 'grass', 0.045, -1, H.roadY, 0);
	H.patch(m, f, 19, 13, 'concrete', 0.075, 0.2);
	const kit = new P(), pale = [0.60, 0.56, 0.48], blue = [0.05, 0.30, 0.36];
	for (const [a, b, w, d] of [[-7, 0, 9, 4], [6, 4, 7, 5.5], [8, -6, 6, 3]]) { kit.b(a - w - 0.5, -0.3, b - d - 0.5, a + w + 0.5, 0.16, b + d + 0.5, pale, 0.9); kit.b(a - w, -0.2, b - d, a + w, 0.18, b + d, blue, 0.08); }
	for (let a = -17; a <= 17; a += 3.4) for (const b of [-11.6, 11.6]) { kit.b(a - 0.04, 0, b - 0.04, a + 0.04, 2.3, b + 0.04, pale, 0.8); const c = Math.round(a) % 2 ? [0.62, 0.30, 0.16] : [0.70, 0.64, 0.52]; for (const s of [[1, 0], [0, 1], [-1, 0], [0, -1]]) face(kit, [[a, 2.7, b], [a + (s[0] - s[1]) * 1.3, 2.25, b + (s[1] + s[0]) * 1.3], [a + (s[0] + s[1]) * 1.3, 2.25, b + (s[1] - s[0]) * 1.3], [a, 2.7, b]], c, 0.95, [s[0], 2, s[1]]); }
	H.stamp(H.chunkAt(m).kit, kit, m, y, f);
	for (let k = 0; k < 14; k++) { const t = k / 14 * Math.PI * 2; H.tree(q.at(Math.cos(t) * (hw - 4), Math.sin(t) * (hd - 4)), k % 3 ? ['tree_palm_date'] : PALMS, undefined, 0.15); }
	for (let k = 0; k < 16; k++) { const v = q.at(R.range(-hw + 2, hw - 2), (R() < 0.5 ? -1 : 1) * R.range(15, hd - 1)); H.put(R() < 0.5 ? 'bush' : 'agave', v, H.roadY(v), [1, 0], R.range(0.7, 1.2), [0.85, 1, 0.8]); }
}
function parked(H, m, f, hw, hd) {
	const q = around(H, m, f);
	H.carPark(m, f, hw, hd);
	for (let a = -hw + 5; a < hw; a += 16) H.tree(q.at(a, hd - 0.6), H.land(m) === 'resort' ? ['tree_palm_date'] : SHADE, undefined, 0.12);
}
function grove(H, m, f, hw, hd) {
	H.patch(m, f, hw, hd, 'grass', 0.045, -1, H.roadY, 0);
	for (const [a, b] of [[-0.6, -0.6], [0.6, -0.5], [-0.5, 0.6], [0.55, 0.6], [0, 0]]) H.tree(add(add(m, mul(right(f), a * hw)), mul(f, b * hd)), PALMS, undefined, 0.15);
}
/** Flats of two floors on both sides of a watered court. */
function courts(H, m, f, hw, hd) {
	const { R } = H, q = around(H, m, f);
	H.patch(m, f, hw, 6, 'grass', 0.045, -1, H.roadY, 0);
	farYard(H, m, f, hw, 6, LAWN);
	for (const s of [-1, 1]) { const g = mul(f, s), c = q.at(0, -s * (hd - 4)); H.dress(c, g, H.building(c, g, hw - 1.5, 4, 6.6, 14, {}), (k) => { gallery(k, hw - 1.5, 4, 6.6); coping(k, hw - 1.5, 4, 6.6, TILE); }, true); }
	for (const a of [-0.7, 0, 0.7]) H.tree(q.at(a * hw, R.range(-1.5, 1.5)), a ? ['tree_fig'] : ['tree_palm_date'], undefined, 0.15);
}
/** What lies behind the old houses: grass that somebody waters, or packed earth, under a tree or two. */
function backyard(H, m, f, hw, hd) {
	const { R } = H, q = around(H, m, f);
	if (R() < 0.6) { const w = hw * R.range(0.6, 1), d = hd * R.range(0.6, 1); H.patch(m, f, w, d, 'grass', 0.04, -1, H.roadY, 0); farYard(H, m, f, w, d, LAWN); }
	for (const a of [-0.55, 0.55]) if (R() < 0.8) H.tree(q.at(a * hw, R.range(-0.6, 0.6) * hd), R() < 0.75 ? ['tree_fig', 'tree_fig', 'tree_mesquite'] : ['tree_palm_small', 'tree_palm_date'], undefined, 0.2);
}
/** A field of shipping boxes under cranes: what a port mostly is. */
function field(H, m, f, hw, hd) {
	const { R } = H, q = around(H, m, f);
	H.patch(m, f, hw, hd, 'asphalt', 0.045, 0.75);
	const cols = Math.floor((hw * 2 - 14) / 13.4 + 1e-6) + 1, rows = Math.floor((hd * 2 - 6) / 2.75 + 1e-6) + 1;
	const place = (c, r) => { const b = -hd + 3 + r * 2.75; return Math.abs(Math.round(b / 2.75)) % 7 === 6 ? null : q.at(-hw + 7 + c * 13.4, b); };
	pile(H, cols, rows, place, (c, r) => { const p = place(c, r), n = Math.round(clamp(noise(p[0] / 16, p[1] / 16, 8) * 6.5 - 0.6, 0, 5)); if (n) toss(R, n + 1); return n; }, right(f));
	// One color to a yard, and not a crane over every row.
	const own = R.pick(CRANES);
	for (let a = -hw + 13; a < hw; a += 26.8) if (R() < 0.45) { const g = q.at(a, R.range(-0.7, 0.7) * hd); H.put('crane_yard', g, H.roadY(g), right(f), 1, own); }
}
/** Round tanks inside a low bank. */
function tanks(H, m, f, hw, hd) {
	const { R } = H, kit = new P(), y = H.roadY(m), n = 20, q = around(H, m, f);
	for (const [a, b] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) {
		if (R() < 0.15) continue;
		const x = a * 14, z = b * 14, r = R.range(8, 11.5), h = R.range(9, 14), c = R.pick([[0.66, 0.64, 0.58], [0.60, 0.55, 0.46], [0.70, 0.69, 0.66]]), at = (i, s = r) => [x + Math.cos(i / n * Math.PI * 2) * s, z + Math.sin(i / n * Math.PI * 2) * s];
		for (let i = 0; i < n; i++) { const [A, B] = [at(i), at(i + 1)], o = [(A[0] + B[0]) / 2 - x, 0, (A[1] + B[1]) / 2 - z]; face(kit, [[A[0], -0.5, A[1]], [B[0], -0.5, B[1]], [B[0], h, B[1]], [A[0], h, A[1]]], c, 0.6, o); face(kit, [[A[0], h, A[1]], [B[0], h, B[1]], [x, h + 1.3, z], [x, h + 1.3, z]], c.map((v) => v * 0.9), 0.7, [0, 1, 0]); }
		H.box(q.at(x, -z), y + h / 2, f, r * 0.8, h / 2, r * 0.8);
	}
	for (const [x0, z0, x1, z1] of [[-hw + 1, -hd + 1, hw - 1, -hd + 1.5], [-hw + 1, hd - 1.5, hw - 1, hd - 1], [-hw + 1, -hd + 1, -hw + 1.5, hd - 1], [hw - 1.5, -hd + 1, hw - 1, hd - 1]]) kit.b(x0, -0.5, z0, x1, 1.1, z1, CONC, 0.95);
	const c = H.chunkAt(m); H.stamp(c.kit, kit, m, y, f); H.stamp(c.far, kit, m, y, f);
}
function plainShed(H, m, f, hw, hd) {
	const { R } = H, h = R.range(8, 12), top = H.building(m, f, hw - 2, hd - 6, h, 9, {}), q = around(H, m, f);
	H.dress(m, f, top, (k) => coping(k, hw - 2, hd - 6, h, [0.44, 0.42, 0.38], 0.05, 0.1));
	for (let a = -hw + 5; a < hw - 4; a += 5.4) if (R() < 0.35) { const c = q.at(a, hd + 0.4); R(); single(H, c, mul(f, -1), H.roadY(c) + 0.05, hash2(Math.round(c[0]), Math.round(c[1]), 9) < 0.7); }
}
function store(H, m, f) { const h = H.R.range(8, 10.5), top = H.building(m, f, 40, 26, h, 10, { name: H.R.pick(BIG), sign: h - 1.6 }); H.dress(m, f, top, (k) => { coping(k, 40, 26, h); k.b(-9, 4.2, -29.4, 9, 4.8, -26, CREAM, 0.9, ''); for (const x of [-8, 8]) k.b(x - 0.8, 0, -29.2, x + 0.8, h + 1, -26, CAP, 0.9, 'u'); }, true); }
function tallOffice(H, m, f) { const h = H.R.int(4, 9) * 3.7 + 1; H.dress(m, f, H.building(m, f, 22, 9.5, h, 11, {}), (k) => coping(k, 22, 9.5, h, CREAM, 0.35, 0.5), true); }

/** The middle of each block that is larger than two rows of lots, and the wharf along the water. */
function inside(H, edges, HALF) {
	const { R } = H, near = new Map(), cell = 100, STEP = 12;
	for (const e of edges) if (e.cls !== 'alley') for (let s = 0; s < e.len; s += 15) { const p = e.path.at(s), k = `${Math.floor(p[0] / cell)},${Math.floor(p[1] / cell)}`; if (!near.has(k)) near.set(k, []); near.get(k).push([p, e, s]); }
	const street = (p) => { let best = null, d = 1e9; const i = Math.floor(p[0] / cell), j = Math.floor(p[1] / cell); for (let r = 0; r < 4 && !best; r++) for (let a = i - r - 1; a <= i + r + 1; a++) for (let b = j - r - 1; b <= j + r + 1; b++) for (const q of near.get(`${a},${b}`) || []) { const v = dist(q[0], p); if (v < d) { d = v; best = q; } } return best && { d, f: right(best[1].path.dir(best[2])) }; };
	const spots = [];
	for (let x = -HALF + 40; x < HALF - 40; x += STEP) for (let z = -HALF + 40; z < HALF - 40; z += STEP) { const L = H.land([x, z]); if (FILL[L]) spots.push([[x, z], L]); }
	// Cranes that load ships, along the edge of deep water, looking out over it.
	const cranes = [];
	for (const [p, L] of spots) {
		const g = H.water(p);
		if (L !== 'port' || g < 16 || g > 32 || cranes.some((q) => dist(q, p) < 62)) continue;
		const n = [H.water([p[0] + 4, p[1]]) - H.water([p[0] - 4, p[1]]), H.water([p[0], p[1] + 4]) - H.water([p[0], p[1] - 4])], l = Math.hypot(...n);
		if (l < 4) continue;
		const f = mul(n, -1 / l);
		if (!H.lot(p, f, 10, 11)) continue;
		H.lot(p, f, 11, 12, true); H.patch(p, f, 11, 12, 'concrete', 0.05, 0.7);
		const y = H.roadY(p); H.put('crane_quay', p, y, f); cranes.push(p);
		for (const [a, b] of [[-8, -9], [8, -9], [-8, 9], [8, 9]]) H.box(add(add(p, mul(right(f), a)), mul(f, b)), y + 14, f, 0.9, 14, 0.9);
		const far = new P(); quayFar(far); H.stamp(H.chunkAt(p).far, far, p, y, f);
	}
	for (const [p, L] of spots) {
		if (!H.lot(p, [0, 1], 6, 6)) continue;
		const w = street(p);
		if (!w || w.d < 34 || H.water(p) < 50) continue;
		for (const [hw, hd, often, put] of FILL[L]) {
			if (hash2(Math.round(p[0]), Math.round(p[1]), hw + hd) > often) continue;
			const f = hash2(Math.round(p[0]), Math.round(p[1]), 7) < 0.5 ? w.f : mul(w.f, -1);
			if (!H.lot(p, f, hw + 2, hd + 2) || H.land(add(p, mul(right(f), hw))) !== L || H.land(add(p, mul(right(f), -hw))) !== L) continue;
			// A lot for cars asks for its own ground.
			if (put !== parked) H.lot(p, f, hw + 1.5, hd + 1.5, true);
			put(H, p, f, hw, hd);
			break;
		}
	}
	// What is left between them is one paved yard, or at the hotels lawns and squares that run into each other, with palms in groups.
	for (const [spot, L] of spots) for (const [a, b] of [[-3, -3], [3, -3], [-3, 3], [3, 3]]) {
		const p = add(spot, [a, b]);
		if (L === 'downtown' || L === 'urban' || !H.lot(p, [0, 1], 1.5, 1.5)) continue;
		const w = street(p);
		if (!w || w.d < 30 || H.water(p) < 12) continue;
		const green = L === 'resort' && noise(p[0] / 75, p[1] / 75, 14) > 0.56, half = STEP / 4 + 0.02;
		if (green) H.patch(p, [0, 1], half, half, 'grass', 0.03, -1, H.roadY, 0);
		else H.patch(p, [0, 1], half, half, L === 'port' || L === 'resort' ? 'concrete' : 'asphalt', 0.02, 0.7 + 0.25 * noise(p[0] / 90, p[1] / 90, 14));
		if (L !== 'port' && noise(p[0] / 40, p[1] / 40, 23) > (green ? 0.5 : 0.7) && R() < 0.14) H.tree(add(p, [R.range(-3, 3), R.range(-3, 3)]), L === 'resort' ? ['tree_palm_date', ...PALMS] : SHADE, undefined, 0.15);
	}
	return cranes.length;
}

// -------------------------------------------------------------- from far off
/** A quay crane as a few beams: its boom over the water is what one sees of a port from anywhere. */
function quayFar(k) { const c = [0.36, 0.40, 0.42]; for (const x of [-8, 8]) for (const z of [-9, 9]) k.b(x - 0.7, 0, z - 0.7, x + 0.7, 36, z + 0.7, c, 0.6, ''); k.b(-1.6, 35, -56, 1.6, 38, 24, c, 0.6, ''); k.b(-0.7, 38, -8, 0.7, 58, -6, c, 0.6, ''); }
const UP = [0, 1, 0];
/** The ground before a house, as one flat piece: a little higher than it lies, for the ground is coarse there. */
function farYard(H, m, f, hw, hd, c) {
	const r = right(f), y = Math.max(...[[-1, -1], [1, 1], [1, -1], [-1, 1]].map(([a, b]) => H.roadY(add(add(m, mul(r, a * hw)), mul(f, b * hd))))) + 0.2, q = (a, b) => { const p = add(add(m, mul(r, a * hw)), mul(f, b * hd)); return [p[0], y, p[1]]; };
	H.chunkAt(m).far.get('flat').quad(q(-1, 1), q(1, 1), q(1, -1), q(-1, -1), Array(4).fill([c[0], c[1]]), [c[2], 1], UP);
}
/** The ground of the hotels, and as far past their district as one of them can reach. */
const byHotels = (H, [x, z], L) => L === 'resort' || (L !== 'rural' && [[-90, 0], [90, 0], [0, -90], [0, 90]].some(([a, b]) => H.land([x + a, z + b]) === 'resort'));
function farBox(kit, m, f, hw, hd, y, h, c, roof = c, open = false) {
	const S = kit.get('flat'), r = right(f), q = (a, b, u) => { const p = add(add(m, mul(r, a * hw)), mul(f, b * hd)); return [p[0], y + u, p[1]]; }, uv = (k) => Array(4).fill([k[0], k[1]]);
	S.quad(q(1, 1, h), q(-1, 1, h), q(-1, 1, -1), q(1, 1, -1), uv(c), [c[2], 0.9], [f[0], 0, f[1]]);
	S.quad(q(-1, -1, h), q(1, -1, h), q(1, -1, -1), q(-1, -1, -1), uv(c), [c[2], 0.9], [-f[0], 0, -f[1]]);
	S.quad(q(1, -1, h), q(1, 1, h), q(1, 1, -1), q(1, -1, -1), uv(c), [c[2], 0.9], [r[0], 0, r[1]]);
	S.quad(q(-1, 1, h), q(-1, -1, h), q(-1, -1, -1), q(-1, 1, -1), uv(c), [c[2], 0.9], [-r[0], 0, -r[1]]);
	if (!open) S.quad(q(-1, 1, h), q(1, 1, h), q(1, -1, h), q(-1, -1, h), uv(roof), [roof[2], 0.95], UP);
}
function farHouse(kit, m, f, hw, hd, y, [, , , eaves, rise, roof], color) {
	const c = color.map((v) => v * 0.9);
	farBox(kit, m, f, hw, hd, y, eaves, c, roof, rise > 0);
	if (!rise) return;
	const S = kit.get('flat'), r = right(f), q = (a, b, u) => { const p = add(add(m, mul(r, a)), mul(f, b)); return [p[0], y + u, p[1]]; }, uv = Array(4).fill([roof[0], roof[1]]), e = 0.4, in_ = Math.max(0, hw - hd);
	const L = q(-in_, 0, eaves + rise), M = q(in_, 0, eaves + rise), A = q(-hw - e, hd + e, eaves), B = q(hw + e, hd + e, eaves), C = q(hw + e, -hd - e, eaves), D = q(-hw - e, -hd - e, eaves);
	for (const [g, o] of [[[A, B, M, L], [f[0], 2, f[1]]], [[C, D, L, M], [-f[0], 2, -f[1]]], [[B, C, M], [r[0], 2, r[1]]], [[D, A, L], [-r[0], 2, -r[1]]]]) { const n = faceNormal(g[0], g[1], g[2], g[3] || g[2]), t = n[1] < 0 ? [g[0], ...g.slice(1).reverse()] : g, l = Math.hypot(...o), k = t.map((p) => S.vert(p, o.map((v) => v / l), uv[0], [roof[2], 0.95])); S.tri(k[0], k[1], k[2]); if (k[3] !== undefined) S.tri(k[0], k[2], k[3]); }
}

export default {
	id: 'southwest', prefabs: PREFABS, homes: HOMES, siding: PLASTER, shops: SHOPS, big: BIG, walls: BLOCK,
	facades: [7, 8, 9, 10, 11, 12, 13, 14], roof: (style) => style === 9 || style === 10 ? [0.40, 0.385, 0.355] : [0.31, 0.29, 0.255], fill: [7, 7, 7],
	trees: { street: SHADE, wood: ['tree_mesquite', 'tree_paloverde'], town: ['tree_palm_date', 'tree_palm_tall_b'] },
	tones: { tree_palm_tall_a: [1.7, 1.15, 0.9], tree_palm_tall_b: [1.6, 1.15, 0.9], tree_palm_date: [1.8, 1.25, 1.1], tree_palm_small: [1.8, 1.35, 1.0], tree_yucca_a: [2.0, 1.2, 1.2], tree_yucca_b: [2.0, 1.2, 1.2] },
	resort: { low: 10, high: 12, key: 0.8 }, site: [0.62, 0.5, 0.36],
	lots, inside, alley: ['cart', [0.07, 0.12, 0.15]],
	/** Palms at an even distance along the large streets and some of the old ones, small trees elsewhere: only what somebody waters. */
	avenue(H, e, a, b, { spot, free, clear, topY }) {
		const L = H.land(e.path.at(e.len / 2)), { R } = H, big = ['major', 'main', 'minor'].includes(e.cls), old = L === 'urban' && hash2(e.name.length, e.name.charCodeAt(1), 6) < 0.6;
		if (e.sec.verge < 0.9 && e.sec.walk < 3) return;
		const palms = L === 'resort' ? ['tree_palm_date'] : big || old ? PALMS : null, step = L === 'resort' ? 13 : palms ? 17 : 0;
		if (L === 'rural' || L === 'port') return;
		// Out in the desert few streets have trees, and those have a row of cottonwoods.
		if (L === 'highway' && !big && hash2(e.name.length, e.name.charCodeAt(0), 12) > 0.3) return;
		const small = L === 'urban' ? ['tree_fig'] : L === 'highway' ? ['tree_cottonwood'] : SHADE;
		for (const side of [1, -1]) for (let s = a + 6; s < b - 4; s += step || (L === 'urban' ? R.range(11, 20) : R.range(18, 40))) {
			const o = e.sec.verge > 0.9 ? e.sec.verge / 2 + 0.15 : 0.85;
			if (!free(s, side, 2) || R() < (palms ? 0.12 : L === 'urban' ? 0.25 : 0.5)) continue;
			// Not where the pavement grows wider or narrower.
			if ([-5, 5].some((d) => Math.abs(H.width(e, clamp(s + d, 0, e.len), side) - H.width(e, s, side)) > 0.3)) continue;
			const p = spot(s, side, o);
			if (clear(p, 5) && !(H.chunkAt(p).poles || []).some((q) => dist(q, p) < 4)) H.tree(p, palms || small, topY(p), 0.1);
		}
	},
	/** One spot of ten meters where nothing was built. Low plants come several to a piece, and stop where they are too small to see. */
	wild(H, [x, z], i, j, L) {
		// The ground of the hotels is lawn, all that is not paved.
		if (byHotels(H, [x, z], L)) return;
		const { R } = H, k = hash2(i, j, 3), t = hash2(i, j, 9), open = L === 'rural', damp = H.damp([x, z]), y = H.landY(x, z), turn = [Math.cos(t * 6.28), Math.sin(t * 6.28)], free = (r) => H.lot([x, z], [1, 0], r, r);
		const low = (name, tint, r = 1.6, size = R.range(0.8, 1.25)) => { if (free(r)) H.put(name, [x, z], y, turn, size, tint); };
		if (damp > 0.3 && k < damp * 0.5) { if (free(2.5)) H.tree([x, z], t < 0.6 && damp > 0.6 ? ['tree_cottonwood'] : ['tree_mesquite']); return; }
		const full = open ? 0.42 + 0.5 * smooth(0.25, 0.7, noise(x / 130, z / 130, 41)) : 0.13, high = smooth(0.45, 0.6, noise(x / 320, z / 320, 57)) * (open ? 1 : 0);
		if (k > full) { if (open && t < 0.05) low('scrub_rocks', [1, 1, 1], 1.6, R.range(0.8, 2.6)); return; }
		const g = R.range(0.8, 1.15);
		if (t < 0.36) low('scrub_creosote_a', [g * 1.1, g, g * 0.85], 3.6);
		else if (t < 0.60) low('scrub_creosote_b', [g, g, g * 0.9], 2.6);
		else if (t < 0.84) low('scrub_grass', SCRAP.map((v) => v * g), 3);
		else if (t < 0.90) low('scrub_rocks', [1, 1, 1], 1.6, R.range(0.7, 1.8));
		else if (t < 0.93) low('scrub_yucca', [1, 1, 1]);
		else if (t < 0.95) low('scrub_pads', [1, 1, 1]);
		else if (t < 0.95 + 0.045 * high) { if (free(1.6)) H.tree([x, z], ['tree_yucca_a', 'tree_yucca_b']); } else if (t > 0.99 && free(2)) H.tree([x, z], SHADE);
	},
	/** First how wild the ground is, or -1 where it is watered lawn; then how much of it is packed bare. */
	soil: ([x, z], D, L, H) => L === 'rural' ? [lerp(0.55 + 0.45 * smooth(0.3, 0.6, noise(x / 130, z / 130, 41)), -1, smooth(0.65, 0.9, H.damp([x, z]))), 0] : ['port', 'industrial', 'downtown'].includes(L) ? [0, 0.85]
		// Half green: at the hotels and the shops everywhere, in the old city more or less of it. Never below -0.5, or blades of grass come up through the paving.
		: byHotels(H, [x, z], L) ? [-0.49, 0] : L === 'office' || L === 'retail' ? [-0.45, 0.05] : L === 'urban' ? [lerp(-0.33, -0.49, smooth(0.35, 0.6, noise(x / 70, z / 70, 31))), 0.1]
		: L === 'highway' ? [0.1, 0.55 * smooth(0.4, 0.65, noise(x / 90, z / 90, 33))] : [0.1, 0.15],
	/** The strip beside a street is one kind of gravel along its whole length; at the hotels it is lawn. */
	verge: (e, L) => L === 'resort' || L === 'office' ? [-1, 0] : L === 'rural' ? [0.05, 0] : [hash2(e.name.length, e.name.charCodeAt(0), 8), 0],
	/** A palm is a line with a tuft on it, and the desert's own trees are wide and low. */
	far(L, [x, z, y, s, kind = ''], k, g, sh) {
		const palm = kind.startsWith('tree_palm'), H = { tree_palm_tall_a: 17, tree_palm_tall_b: 13, tree_palm_date: 8.4, tree_palm_small: 3.6, tree_cottonwood: 13, tree_fig: 7.4, tree_yucca_a: 5.2, tree_yucca_b: 3.8 }[kind] || 5.4, h = H * s;
		const lump = (y0, high, w, tone) => {
			const top = L.vert([x, y0 + high, z], [0, 1, 0], [sh, tone]), bot = L.vert([x, y0, z], [0, -1, 0], [sh * 0.6, tone]);
			const ring = [0, 1, 2, 3].map((q) => { const a = q * Math.PI / 2 + k; return L.vert([x + Math.cos(a) * w, y0 + high * 0.5, z + Math.sin(a) * w], [Math.cos(a) * 0.9, 0.4, Math.sin(a) * 0.9], [sh, tone]); });
			for (let q = 0; q < 4; q++) { L.tri(top, ring[q], ring[(q + 1) % 4]); L.tri(bot, ring[(q + 1) % 4], ring[q]); }
		};
		if (!palm) return lump(y + h * 0.42, h * 0.62, (kind === 'tree_cottonwood' ? 4.6 : kind === 'tree_fig' ? 3.3 : kind.startsWith('tree_yucca') ? 1.3 : 3.0) * s * g, 0.12);
		const w = kind === 'tree_palm_date' ? 0.34 : 0.2;
		for (const [a, b] of [[w, 0], [0, w]]) for (const q of [1, -1]) L.quad([x - a * q, y + h, z - b * q], [x + a * q, y + h, z + b * q], [x + a * q, y, z + b * q], [x - a * q, y, z - b * q], Array(4).fill([1, 1]), [0, 0], [b * q / w, 0, -a * q / w]);
		lump(y + h - (kind.includes('tall') ? 1.9 : 1.2) * s, (kind.includes('tall') ? 3.2 : 2.6) * s, (kind.includes('tall') ? 1.55 : kind === 'tree_palm_date' ? 3.0 : 1.6) * s * Math.sqrt(g), 0.05);
	},
	/**
	 * The plain goes on past the edge of the map and rises into bare mountains: one ring of mesh, drawn once. The shader brings it
	 * within what the eye sees without moving it on the screen (mountain.gdshader), so it stands right from anywhere on the map.
	 */
	backdrop({ HALF, landY, seed, ridge = () => 1, sea }) {
		const kit = new P(), S = kit.get('mountain'), N = 480, out = [-1, 0, 250, 800, 1600, 2300, 2900, 3500, 4200, 5000, 6200, 8000], rows = [];
		const edge = (a) => { const c = Math.cos(a), s = Math.sin(a), e = HALF / Math.max(Math.abs(c), Math.abs(s)); return landY(clamp(c * e, -HALF, HALF), clamp(s * e, -HALF, HALF)); };
		// How high the land is all round, and in each direction for some way along the edge: hills at the edge do not go on for ever.
		const round = Array.from({ length: N }, (_, i) => edge(i / N * Math.PI * 2)), plain = round.slice().sort((a, b) => a - b)[N / 4], broad = round.map((_, i) => { let t = 0; for (let k = -30; k <= 30; k++) t += Math.min(round[(i + k + N) % N], plain + 60); return t / 61; });
		const high = (x, z, o) => {
			const a = Math.atan2(z, x), some = ridge(a) * lerp(0.45, 1.25, noise(Math.cos(a) * 1.7 + 9, Math.sin(a) * 1.7 + 9, seed));
			let r = 0, w = 1, q = 1;
			for (let k = 0; k < 4; k++) { r += w * (1 - Math.abs(noise(x / 1900 * q + k * 7, z / 1900 * q, seed + k) * 2 - 1)); w *= 0.48; q *= 2.1; }
			return Math.pow(r / 1.9, 2.1) * some * 1150 * smooth(1300, 4400, o) + smooth(0, 2600, o) * 55 * Math.min(1, ridge(a) * 3);
		};
		// Where there are no mountains and the map names a sea, there is water to the horizon.
		const wet = (a, o) => (sea === undefined ? 0 : smooth(0.12, 0.02, ridge(a)) * smooth(0, 250, o));
		const place = (i, o) => {
			const a = (i / N) * Math.PI * 2, c = Math.cos(a), s = Math.sin(a), e = lerp(HALF / Math.max(Math.abs(c), Math.abs(s)), HALF * 1.2, smooth(0, 1500, o)) + Math.max(o, 0), x = c * e, z = s * e;
			// The first row hangs down from the edge, so that nothing is seen through between two points of it.
			if (o < 0) return [x, round[i] - 90, z];
			const y = lerp(lerp(round[i], broad[i], smooth(0, 800, o)), plain, smooth(500, 3000, o)) - (o ? 0 : 0.8) + high(x, z, o);
			return [x, lerp(y, sea ?? 0, wet(a, o)), z];
		};
		for (const o of out) rows.push(Array.from({ length: N }, (_, i) => place(i, o)));
		const ids = rows.map((r, j) => r.map((p, i) => { const l = Math.max(j, 1), a = rows[l][(i + 1) % N], b = rows[l][(i + N - 1) % N], c = rows[Math.min(l + 1, rows.length - 1)][i], d = rows[Math.max(l - 1, 1)][i], n = faceNormal(a, c, b, d), k = n[1] < 0 ? -1 : 1; return S.vert(p, n.map((v) => v * k), [0, 0], [0, wet((i / N) * Math.PI * 2, out[j])]); }));
		for (let j = 0; j + 1 < rows.length; j++) for (let i = 0; i < N; i++) { const e = (i + 1) % N; S.tri(ids[j][i], ids[j + 1][e], ids[j][e]); S.tri(ids[j][i], ids[j + 1][i], ids[j + 1][e]); }
		// Under the map itself a rough copy of its ground, a little low: it shows only where the squares are too far off to be loaded.
		// Each point is as low as the lowest ground in the four fields round it, so the copy never comes through the real one.
		const C = Math.min(60, Math.round(HALF / 100)), w = HALF * 2 / C, low = [];
		for (let j = 0; j <= C; j++) for (let i = 0; i <= C; i++) { let y = Infinity; for (let b = -4; b <= 4; b++) for (let a = -4; a <= 4; a++) y = Math.min(y, landY(clamp(-HALF + (i + a / 4) * w, -HALF, HALF), clamp(-HALF + (j + b / 4) * w, -HALF, HALF))); low.push(S.vert([-HALF + i * w, y - 4, -HALF + j * w], [0, 1, 0], [0, 0], [1, 0])); }
		for (let j = 0; j < C; j++) for (let i = 0; i < C; i++) { const k = j * (C + 1) + i; S.tri(low[k], low[k + 1], low[k + C + 2]); S.tri(low[k], low[k + C + 2], low[k + C + 1]); }
		return kit.s;
	},
	overview: { town: [214, 203, 186], wood: [212, 198, 168], field: [222, 209, 181], suburb: [226, 215, 193], rest: [218, 208, 190] },
};
