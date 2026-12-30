// Mailboxes, put up when everything else stands. A house asks for one where its lot ends; here it gets the nearest place in
// front of the lot where one can really be: behind the kerb with the door toward the street, where whoever brings the mail
// reaches it, and clear of driveways, corners, crosswalks, bus stops, hydrants, posts and the way of those who walk. What
// fits nowhere is left out. No dice fall here, so nothing else in the city moves.
import { add, sub, mul, dist, dot, right, norm } from './util.mjs';
import { ROOM } from './clearway.mjs';

/** The door is this far behind the face of the kerb, 6 to 8 in, and this much stays free beside it. */
const BACK = 0.2, BESIDE = 0.7;
/** From a driveway, from the crosswalk or corner of a street (people have to be seen there), and from a hydrant. */
const DRIVE = 0.6, CORNER = 6, HYDRANT = 1.6;
const CELL = 6, key = (p) => `${Math.floor(p[0] / CELL)},${Math.floor(p[1] / CELL)}`;

/**
 * `want`: [{ e, side, s, from, to }], the place asked for and how much of the street is in front of the lot. `things` as clearway.mjs
 * takes them, `size` half the width of the box and how far it reaches to the front and to the back of its middle. `no(e, s, side, p)`: other reasons against a
 * place. Gives [{ p, f, e }] and how many got none.
 */
export function placeMailboxes({ net, want, things, size: [hw, front, rear], width, free, KERB, no }) {
	const cells = new Map(), file = (p, r) => { const k = key(p); if (!cells.has(k)) cells.set(k, []); cells.get(k).push([p, r]); };
	for (const t of things) if (!t.soft) for (const p of t.low || t.high || []) file(p, t.what === 'hydrant' ? HYDRANT : 0);
	const crowded = (p) => { for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) for (const [q, r] of cells.get(key(add(p, [i * CELL, j * CELL]))) || []) if (dist(p, q) < Math.max(r, hw + BESIDE - 0.1)) return true; return false; };
	const feet = (p, f) => { const r = right(f), out = []; for (const a of [-hw, 0, hw]) for (const b of [front, 0, -rear]) out.push(add(p, add(mul(r, a), mul(f, b)))); return out; };
	const out = [];
	let none = 0;
	for (const q of want) {
		const { e, side } = q, walk = e.sec.walk > 0 && !(e.oneWalk && side < 0);
		// In the strip of grass. Where there is none and the sidewalk is too narrow to share, behind the sidewalk.
		const near = BACK + front, wide = KERB + e.sec.verge + e.sec.walk, strait = walk && near + rear > KERB + e.sec.verge && wide - near - rear < ROOM.walk, o = strait ? wide + 0.12 + front : near;
		const lo = e.ends[0].xw ? e.ends[0].xw[1] : e.ends[0].cut || 0, hi = e.len - (e.ends[1].xw ? e.ends[1].xw[1] : e.ends[1].cut || 0), bulb = (id) => net.nodes[id].ctl === 'bulb';
		const spots = [];
		for (let s = q.from; s <= q.to + 0.01; s += 0.5) spots.push(s);
		spots.push(q.s);
		spots.sort((a, b) => Math.abs(a - q.s) - Math.abs(b - q.s));
		const fits = (p, f, s) => {
			if (crowded(p)) return false;
			const y = q.y(p);
			for (const t of feet(p, f)) { if (free.road(t, y, 0)) return false; const b = free.beside(t, y); if (b && (b.e !== e || b.side !== side) && s !== null) return false; if (b && free.drive(b, -DRIVE)) return false; }
			return !no(e, s, side, p);
		};
		let at = null;
		for (const s of spots) {
			if (s < lo + (bulb(e.a) ? 0.3 : CORNER) || s > hi - (bulb(e.b) ? 0.3 : CORNER)) continue;
			const p = e.path.offset(s, side * (width(e, s, side) + o)), f = mul(right(e.path.dir(s)), -side);
			if (fits(p, f, s)) { at = { p, f }; break; }
		}
		// Round the end of a dead end, on the kerb of the turnaround as it is drawn.
		if (!at) for (const id of [e.a, e.b]) {
			const n = net.nodes[id];
			if (at || !bulb(id) || dist(q.p, n.p) > 20) continue;
			const list = n.kerbs.map(([a, b]) => { const m = mul(add(a, b), 0.5), d = norm(sub(b, a)), i = right(d), f = dot(sub(n.p, m), i) > 0 ? i : mul(i, -1); return { p: add(m, mul(f, -o)), f }; });
			at = list.sort((a, b) => dist(a.p, q.p) - dist(b.p, q.p)).find((k) => dist(k.p, q.p) < 9 && fits(k.p, k.f, null)) || null;
		}
		if (!at) { none++; continue; }
		out.push({ ...at, e, y: q.y(at.p) });
		for (const t of feet(at.p, at.f)) file(t, 0);
	}
	return { list: out, none };
}
