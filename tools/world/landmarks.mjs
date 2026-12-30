// The big things beside a street that a map asks for by place, put down before the ordinary lots:
//   resorts      { street, near: [x, z], name, wide, rooms }: a tall hotel behind a loop drive with a canopy over it
//   footbridges  { street, near: [x, z] }: a bridge for people over a wide street, with stairs along both sidewalks
//   a node of the plan with `gate: true, portal: 'terminal'`: the gate of a port or a yard, a canopy with booths and a fence
// The side of the street is the one `near` lies on. See docs/maps.md.
import { add, mul, dot, right, dist, sub, norm, spline, Path } from './util.mjs';
import { Kit } from './mesh.mjs';
import { across } from './medians.mjs';

const STEEL = [0.5, 0.51, 0.52], PALE = [0.72, 0.7, 0.66], DARK = [0.06, 0.065, 0.07], GLASS = [0.2, 0.27, 0.3], AMBER = [0.75, 0.5, 0.05];

export function landmarks(ctx) {
	const { MAP, net, width, roadY, chunkAt, stamp, lot, building, driveway, solid, car, R, log, KERB, landY, walls } = ctx, UPN = [0, 1, 0];
	const find = (q, what) => {
		let best = null;
		for (const e of net.edges) if (e.name === q.street) for (let s = 2; s < e.len; s += 2) { const d = dist(e.path.at(s), q.near); if (!best || d < best.d) best = { d, e, s }; }
		if (!best) throw new Error(`${what} on ${q.street}, which is not on this map`);
		const p = best.e.path.at(best.s), d = best.e.path.dir(best.s), side = dot(sub(q.near, p), right(d)) < 0 ? -1 : 1;
		return { ...best, p, dir: d, side, out: mul(right(d), side) };
	};
	const count = { resorts: 0, bridges: 0, gates: 0 };

	for (const q of MAP.resorts || []) {
		const { e, s, p, side, out } = find(q, 'a resort'), f = mul(out, -1), r = right(f), hw = (q.wide || 130) / 2, deep = 58;
		const back = Math.max(...[-hw, 0, hw].map((a) => width(e, Math.min(Math.max(s + a, 0), e.len), side))) + e.sec.verge + e.sec.walk, m = add(p, mul(out, back + 4 + deep)), at = (a, b) => add(add(p, mul(r, a)), mul(out, back + b));
		if (s < hw + 12 || s > e.len - hw - 12 || !lot(m, f, hw, deep)) throw new Error(`no room for ${q.name} on ${q.street}`);
		lot(m, f, hw, deep, true);
		// Podium across the lot, the rooms standing on it, and the canopy before the doors.
		building(at(0, 84), f, hw - 4, 24, 11, walls.low, { name: q.name, sign: 8.6, key: walls.key });
		building(at(0, 88), f, hw - 18, 9.5, 11 + (q.rooms || 18) * 3.4, walls.high, { key: walls.key });
		const y0 = roadY(at(0, 52)), kit = new Kit(), roof = 5.6;
		kit.box([-17, roof, -9], [17, roof + 1.1, 9], PALE, 0.6);
		kit.box([-16.6, roof - 0.04, -8.6], [16.6, roof, 8.6], [0.85, 0.8, 0.68], 0.5, 'tfblr');
		for (const x of [-14.5, -5, 5, 14.5]) for (const z of [-7.6, 7.6]) kit.box([x - 0.45, -0.4, z - 0.45], [x + 0.45, roof, z + 0.45], PALE, 0.6, 'tu');
		const c = chunkAt(at(0, 52));
		stamp(c.kit, kit, at(0, 51), y0, f);
		c.boxes.push(...[at(0, 51)[0], y0 + roof + 0.55, at(0, 51)[1]], 17, 0.55, 9, Math.atan2(-f[0], -f[1]));
		for (const x of [-14.5, -5, 5, 14.5]) for (const z of [-7.6, 7.6]) { const w = at(-x, 51 + z); c.boxes.push(w[0], y0 + roof / 2, w[1], 0.45, roof / 2, 0.45, Math.atan2(-f[0], -f[1])); }
		// In on one side, under the canopy and out on the other.
		// Where the street is narrower, the drive runs on to the sidewalk there.
		const side_ = Math.sign(dot(r, e.path.dir(s))), edge = (a) => width(e, s + a * side_, side) + e.sec.verge + e.sec.walk - back - 0.3;
		const loop = new Path(spline([at(-hw * 0.55, edge(-hw * 0.55)), at(-hw * 0.55, 14), at(-hw * 0.5, 36), at(-hw * 0.3, 49), at(0, 51), at(hw * 0.3, 49), at(hw * 0.5, 36), at(hw * 0.55, 14), at(hw * 0.55, edge(hw * 0.55))], 4)), half = 4.6;
		// On the lawn, which is higher than the drive beside the sidewalk, and in strips narrow enough to lie on it.
		const row = (t, o) => { const v = loop.offset(t, o); return [v[0], Math.max(roadY(v) + KERB - 0.08 + 0.15 * Math.max(0, 1 - Math.min(t, loop.length - t) / 8), landY(v[0], v[1]) + 0.05), v[1]]; }, ss = loop.stations(0, loop.length, 2), ROWS = 4;
		for (let i = 0; i < ss.length - 1; i++) {
			const [a, b] = [ss[i], ss[i + 1]], g = chunkAt(loop.at((a + b) / 2));
			for (let m = 0; m < ROWS; m++) {
				const o0 = half * (m * 2 / ROWS - 1), o1 = half * ((m + 1) * 2 / ROWS - 1), k = [row(a, o0), row(b, o0), row(b, o1), row(a, o1)];
				g.kit.get('concrete').quad(k[0], k[1], k[2], k[3], k.map((v) => [v[0], v[2]]), [0.15, 0], UPN);
				solid(g, k[0], k[1], k[2]); solid(g, k[0], k[2], k[3]);
			}
		}
		const along = dot(r, e.path.dir(s));
		for (const a of [-1, 1]) driveway(e, s + a * hw * 0.55 * Math.sign(along), side, half, back, 'concrete');
		// Water in the round of the drive: a low wall round a pool.
		const mid = at(0, 24), ring = 18, y1 = roadY(mid), w0 = chunkAt(mid);
		for (let i = 0; i < ring; i++) {
			const u = (k, rad, h) => { const t = -k / ring * Math.PI * 2; return [mid[0] + Math.cos(t) * rad, y1 + h, mid[1] - Math.sin(t) * rad]; }, n = norm([u(i + 0.5, 1, 0)[0] - mid[0], u(i + 0.5, 1, 0)[2] - mid[1]]);
			const wall = [u(i + 1, 8, 0.55), u(i, 8, 0.55), u(i, 8, -0.4), u(i + 1, 8, -0.4)], cap = [u(i, 7.5, 0.55), u(i, 8, 0.55), u(i + 1, 8, 0.55), u(i + 1, 7.5, 0.55)];
			w0.kit.get('concrete').quad(...wall, null, [0.1, 0], [n[0], 0, n[1]]); w0.kit.get('concrete').quad(...cap, null, [0.1, 0], UPN);
			w0.kit.get('water').quad(u(i, 0, 0.4), u(i, 7.5, 0.4), u(i + 1, 7.5, 0.4), u(i + 1, 0, 0.4), null, [0, 0], UPN);
			solid(w0, wall[0], wall[1], wall[2]); solid(w0, wall[0], wall[2], wall[3]); solid(w0, u(i, 0, 0.4), cap[1], cap[2]);
		}
		for (let i = 0; i < 3; i++) if (R() < 0.8) { const t = loop.length * (0.3 + i * 0.07), v = loop.offset(t, half - 1.2); car(v, loop.dir(t), () => row(t, half - 1.2)[1]); }
		count.resorts++;
	}

	for (const q of MAP.footbridges || []) {
		const { e, s, p, dir } = find(q, 'a footbridge'), rr = right(dir), c = chunkAt(p), kit = new Kit(), W = [-1, 1].map((d) => width(e, s, d) + e.sec.verge + e.sec.walk + 4.6);
		// In the bridge's own space x runs to the right across the street and z against it; the deck clears trucks by 18 ft.
		const isle = e.sec.median ? across(e, s) : null, f = dir, base = Math.max(...[-W[0], 0, W[1]].map((o) => roadY(e.path.offset(s, o)))), deck = base + 6.1, H = deck - base, wide = 1.9;
		for (const [o, d] of [[-W[0], -1], [W[1], 1]]) { const m = e.path.offset(s, o + d * 0.4); if (!lot(add(m, mul(dir, 7)), dir, 1.1, 10)) throw new Error(`no room for the stairs of the footbridge on ${q.street}`); lot(add(m, mul(dir, 7)), dir, 2, 11, true); }
		kit.box([-W[0] - 1.4, H - 0.55, -wide], [W[1] + 1.4, H, wide], STEEL, 0.6);
		// Glass at both sides, open where the stairs come up at the far end of each landing.
		for (const z of [-wide, wide]) {
			const open = z < 0 ? 2.6 : 0;
			kit.box([-W[0] - 1.4 + open, H, z - 0.05], [W[1] + 1.4 - open, H + 1.25, z + 0.05], GLASS, 0.15);
			kit.box([-W[0] - 1.4 + open, H + 1.25, z - 0.09], [W[1] + 1.4 - open, H + 1.33, z + 0.09], STEEL, 0.4);
		}
		for (const x of [-W[0] - 1.35, W[1] + 1.35]) kit.box([x - 0.05, H, -wide], [x + 0.05, H + 1.25, wide], GLASS, 0.15);
		const posts = [-W[0] + 0.7, W[1] - 0.7, ...(isle && isle[1] - isle[0] > 1.6 ? [(isle[0] + isle[1]) / 2] : [])];
		for (const x of posts) kit.box([x - 0.45, -0.8, -0.45], [x + 0.45, H - 0.5, 0.45], PALE, 0.8, 'tu');
		const steps = 36, run = 0.3, rise = H / steps;
		const place = (x, z, y) => { const v = add(add(p, mul(rr, x)), mul(f, -z)); return [v[0], y, v[1]]; }, yaw = Math.atan2(-f[0], -f[1]);
		for (const [o, d] of [[-W[0], -1], [W[1], 1]]) {
			// The stairs go down ahead of the deck, behind the sidewalk.
			const x0 = Math.min(o - d * 1.2, o + d * 1.4), x1 = Math.max(o - d * 1.2, o + d * 1.4), g = roadY(add(e.path.offset(s, o), mul(dir, wide + steps * run))) + KERB - base;
			for (let k = 0; k < steps; k++) { const z = -wide - k * run, y = H - (k + 1) * (H - g) / (steps + 1); kit.box([x0, y - rise * 1.6, z - run], [x1, y, z], PALE, 0.9, 'u'); }
			for (const x of [x0, x1]) kit.tube([[x, H + 1, -wide], [x, g + 1, -wide - steps * run]], 0.035, STEEL, 0.4, 6);
			const [a, b, u, v] = [place(x0, -wide, base + H), place(x1, -wide, base + H), place(x1, -wide - (steps + 1) * run, base + g), place(x0, -wide - (steps + 1) * run, base + g)];
			solid(c, a, u, b); solid(c, a, v, u);
		}
		stamp(c.kit, kit, p, base, f);
		const box = (x, z, y, hx, hy, hz) => { const v = place(x, z, y); c.boxes.push(v[0], v[1], v[2], hx, hy, hz, yaw); };
		const mid = (W[1] - W[0]) / 2, L = (W[0] + W[1]) / 2 + 1.4;
		box(mid, 0, deck - 0.27, L, 0.27, wide); box(mid, wide, deck + 0.6, L, 0.6, 0.05); box(mid, -wide, deck + 0.6, L - 2.6, 0.6, 0.05);
		for (const x of posts) box(x, 0, base + H / 2, 0.45, H / 2, 0.45);
		(e.over ||= []).push(s);
		for (const x of posts) { const v = place(x, 0, 0); (c.sigs ||= []).push([v[0], v[2]]); }
		// Far off it is a bar over the street.
		const far = new Kit(); far.box([-W[0] - 1.4, H - 0.55, -wide], [W[1] + 1.4, H + 1.2, wide], STEEL, 0.6); stamp(c.far, far, p, base, f);
		count.bridges++;
	}

	for (const n of net.nodes) if (n.portal === 'terminal') {
		const l = n.legs[0], e = l.e, f = l.d, at = (d) => add(n.p, mul(f, d)), c = chunkAt(at(9)), y = roadY(at(9)), kit = new Kit(), W = Math.max(width(e, 2, 1), width(e, 2, -1)) + 0.6;
		if (n.ctl !== 'gate') throw new Error('a portal has to stand at a gate');
		// A canopy over the lanes on four legs, a booth on each side, and the fence that runs away from it.
		kit.box([-W - 3.4, 6.2, -4], [W + 3.4, 7.1, 4], AMBER, 0.6);
		kit.box([-W - 3.3, 6.15, -3.9], [W + 3.3, 6.2, 3.9], [0.8, 0.8, 0.78], 0.6, 'tfblr');
		for (const x of [-W - 2.8, W + 2.8]) for (const z of [-3.2, 3.2]) kit.box([x - 0.2, -0.5, z - 0.2], [x + 0.2, 6.2, z + 0.2], STEEL, 0.5, 'tu');
		for (const m of [-1, 1]) {
			kit.box([m * (W + 1.6) - 0.95, -0.3, -1.8], [m * (W + 1.6) + 0.95, 1.05, 1.8], PALE, 0.7, 'u');
			kit.box([m * (W + 1.6) - 0.92, 1.05, -1.77], [m * (W + 1.6) + 0.92, 2.2, 1.77], GLASS, 0.12, 'tu');
			kit.box([m * (W + 1.6) - 1.05, 2.2, -1.95], [m * (W + 1.6) + 1.05, 2.42, 1.95], DARK, 0.6);
			for (let k = 0; k < 14; k++) { const x = m * (W + 3.4 + k * 3); kit.tube([[x, -0.5, -3.2], [x, 2.4, -3.2]], 0.045, STEEL, 0.5, 6); }
			for (const h of [0.15, 1.25, 2.35]) kit.box([m > 0 ? W + 3.4 : -W - 42.4, h - 0.025, -3.22], [m > 0 ? W + 42.4 : -W - 3.4, h + 0.025, -3.18], STEEL, 0.5);
		}
		stamp(c.kit, kit, at(9), y, f);
		const yaw = Math.atan2(-f[0], -f[1]), rr = right(f), box = (x, z, h, hx, hy, hz) => { const v = add(add(at(9), mul(rr, x)), mul(f, -z)); c.boxes.push(v[0], y + h, v[1], hx, hy, hz, yaw); };
		for (const m of [-1, 1]) { box(m * (W + 1.6), 0, 1.2, 1, 1.2, 1.9); box(m * (W + 22.9), -3.2, 1.2, 19.5, 1.2, 0.05); lot(add(at(9), mul(rr, m * (W + 22))), f, 21, 4.5, true); }
		(e.over ||= []).push(l.end === 0 ? 9 : e.len - 9);
		count.gates++;
	}
	if (count.resorts + count.bridges + count.gates) log(`${count.resorts} resorts, ${count.bridges} footbridges, ${count.gates} terminal gates`);
}
