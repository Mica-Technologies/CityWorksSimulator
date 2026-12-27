// The lane beside a row of shops, for the truck that empties the dumpster behind them. A map asks for it with
// `trash: { malls: true }`; the game sends its front loader to the places in world.json's `dumpsters`.
import { add, mul, right } from './util.mjs';
import { Kit } from './mesh.mjs';

/** Half the lane's width, and what a front loader needs before the pockets to come in straight. */
export const LANE = 3.2, RUN = 24;

/**
 * A lane from the street to the back of a building, with walls on three sides of a dumpster at its end.
 * `at(o, along)` is a place `o` behind the sidewalk and `along` the street; `out` points away from the street; `x` is where along the
 * street the middle of the lane is, and `deep` where the back of the building is, from the sidewalk. Gives the place for world.json, or null where there is no room.
 */
export function backLot(H, { e, s, side, at, out, x, deep, walk, name }) {
	const { lot, patch, driveway, chunkAt, roadY, stamp } = H, f = mul(out, -1), end = deep + 2.6, m = at(end / 2, x);
	if (end < RUN || s + x + LANE > e.len - (e.ends[1].cut || 0) - 6 || !lot(m, f, LANE, end / 2)) return null;
	lot(m, f, LANE, end / 2, true);
	patch(m, f, LANE, end / 2, 'asphalt', 0.03, 0.6);
	driveway(e, s + x, side, LANE + 0.2, walk + 0.6, 'asphalt');
	const p = at(end - 1.6, x), y = roadY(p) + 0.03, r = right(f);
	// Walls 1.8 m high on three sides, in the lane's own measures: x along the back of it, z toward the street.
	const walls = new Kit(), W = LANE - 0.5, y0 = -0.4, mid = at(end - 1.5, x);
	for (const [x0, z0, x1, z1] of [[-W, 1.28, W, 1.48], [-W - 0.2, -1.4, -W, 1.48], [W, -1.4, W + 0.2, 1.48]]) {
		walls.box([x0, y0, z0], [x1, 1.8, z1], [0.50, 0.43, 0.34], 0.95, 'u');
		const q = add(add(mid, mul(r, (x0 + x1) / 2)), mul(f, -(z0 + z1) / 2));
		chunkAt(q).boxes.push(q[0], y + 0.9, q[1], (x1 - x0) / 2, 0.9, (z1 - z0) / 2, Math.atan2(-f[0], -f[1]));
	}
	stamp(chunkAt(mid).kit, walls, mid, y, f);
	return { p: [p[0], y, p[1]], t: out, e: e.id, s: s + x, side, name };
}
