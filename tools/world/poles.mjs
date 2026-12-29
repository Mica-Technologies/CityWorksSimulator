// Dresses the poles that grid.mjs has laid out: which kind each is, what it looks like and where it holds its wires, and what
// goes under the ground because something is in the way of it. Everything follows from the street and the number of a pole,
// so a map comes out the same every time it is built. The models and the places of the wires are in pole_prefabs.mjs.
//
// What the game gets is `look` in grid.json:
//   names, sets, set      the models of each pole: `set` has a number for each pole, `sets` the models by it
//   rigs, rig             where a pole holds its wires, in the same way
//   sag                   how deep each kind of wire hangs
//   under                 pairs of poles (by number in `spans`) between which the telephone goes under the street
//   gaps                  the same between a pole (by its number) and the next one of its street
//   alone                 spans (by number) that have only their high wires over a house, the others are under the ground
//   bare                  spans without the open wires of the arms lower down: a number in `spans`, or -1 less the pole's
//   buried                houses (by number in `drops`) that get theirs from under the ground
import { add, mul, dist, right, hash2 } from './util.mjs';
import { ROLE } from './grid.mjs';
import { HIGH } from './highline.mjs';
import { SAG, PALE_ARMS, rigOf } from './pole_prefabs.mjs';

const POLE = 10;
const at = (G, i) => G.poles.slice(i * POLE, i * POLE + 3), front = (G, i) => G.poles.slice(i * POLE + 3, i * POLE + 5);
/** A place on a pole in the world: x along the street, y up, z back from it. */
const on = (G, i, [x, y, z]) => { const [px, py, pz] = at(G, i), [fx, fz] = front(G, i); return [px - fz * x - fx * z, py + y, pz + fx * x - fz * z]; };
const hangs = ([per, most], a, b) => { const l = Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); return Math.min(per * l * l, most * l); };

/** `region` is the style of the map, `put` as in build.mjs. `room(p, r, e, name, f, foot, pole)`: nothing is within that
 * of a place beside a street, and a model that stands there hides no sign, alone or with its pole. `hides(p, r)`: a post so wide does. */
export function dressPoles({ G, net, region, put, room, hides, log }) {
	const n = G.poles.length / POLE, west = region === 'southwest', P = (i, k) => G.poles[i * POLE + k];
	const three = (i) => G.secs[P(i, 6)].kind !== 'tap', links = Array.from({ length: n }, () => []);
	const link = (a, b) => { links[a].push(b); links[b].push(a); };
	const tall = (i) => G.high?.names?.[G.high.at.findIndex((v, k) => k % 6 === 0 && Math.abs(v - P(i, 0)) < 0.02 && Math.abs(G.high.at[k + 2] - P(i, 2)) < 0.02) / 6] || 'pole_high';
	for (let i = 0; i < n; i++) if (P(i, 9) >= 0) link(i, P(i, 9));
	for (let i = 0; i < G.spans.length; i += 2) link(G.spans[i], G.spans[i + 1]);
	const names = [], sets = [], set = [], rigs = [], rig = [], seen = new Map(), known = new Map(), count = {};
	const number = (list, map, v) => { const k = JSON.stringify(v); if (!map.has(k)) { map.set(k, list.length); list.push(v); } return map.get(k); };
	const name = (k) => { count[k] = (count[k] || 0) + 1; if (!names.includes(k)) names.push(k); return names.indexOf(k); };
	for (let i = 0; i < n; i++) {
		const [x, y, z] = at(G, i), f = front(G, i), e = net.edges[P(i, 5)], role = P(i, 7), has = (r) => (role & r) !== 0;
		const street = hash2(e.id, 1, 31), own = hash2(i, 3, 57), other = hash2(i, 9, 58), dense = ['urban', 'industrial', 'retail'].includes(e.district);
		const gear = has(ROLE.recloser | ROLE.tie | ROLE.riser | ROLE.cap | ROLE.fuse), tx = P(i, 8), kva = tx >= 0 ? G.tx[tx * 11 + 6] : 0;
		// Every wire it has comes from the same side: the line stops here.
		const way = links[i].map((j) => { const q = at(G, j), r = right(f); return ((q[0] - x) * r[0] + (q[2] - z) * r[1]) / Math.max(1, Math.hypot(q[0] - x, q[2] - z)); });
		const stop = way.length > 0 && !gear && !has(HIGH) && (way.every((v) => v > 0.75) ? 'a' : way.every((v) => v < -0.75) ? 'b' : ''), turns = way.length > 1 && way.some((v) => Math.abs(v) < 0.8);
		let kind = 'arm', model = 'pole_utility', more = false;
		if (three(i)) {
			if (stop && !tx_(tx)) { kind = `end_${stop}`; model = `pole_end_${stop}`; }
			else if (!west && street < 0.34 && !has(HIGH) && !has(ROLE.recloser | ROLE.tie | ROLE.cap)) { kind = 'spacer'; model = 'pole_spacer'; }
			else if (gear || tx_(tx) && kva > 60) model = west && dense && street < 0.5 && !gear ? 'pole_dense' : turns ? 'pole_double' : 'pole_utility';
			else if (turns) model = 'pole_double';
			else if (street > (west ? 0.80 : 0.84)) { kind = 'side'; model = 'pole_side'; }
			else if (west && dense && street < 0.5) model = 'pole_dense';
			else if (own < (west ? 0.07 : 0.015)) model = 'pole_metal';
			more = model === 'pole_dense';
		} else {
			kind = 'single'; model = 'pole_single';
			if (has(HIGH)) { kind = 'single_out'; model = 'pole_single_out'; }
			else if (stop && !tx_(tx)) { kind = `single_end_${stop}`; model = `pole_single_end_${stop}`; }
			else if (west && dense && street < 0.30) { model = 'pole_single_arm'; more = true; }
			else if (own < (west ? 0.05 : 0.012) && !gear) model = 'pole_metal_one';
		}
		// Half of the streets have got arms of today since.
		if (west && PALE_ARMS.includes(model) && (street * 7.3) % 1 < 0.5) model += '_pale';
		const parts = [model];
		if (tx_(tx)) parts.push(kva >= 100 && three(i) && kind === 'arm' ? 'line_bank' : `line_tx${kva > 60 ? '_big' : ''}${other < (west ? 0.10 : 0.36) ? '_old' : ''}`);
		for (const [r, k] of [[ROLE.light, 'line_arm'], [ROLE.fuse, 'line_fuse'], [ROLE.recloser, 'line_recloser'], [ROLE.tie, 'line_tie'], [ROLE.riser, 'line_riser'], [ROLE.cap, 'line_cap'], [HIGH, tall(i)]]) if (has(r)) parts.push(k);
		// Here and there the power company measures the wind, or listens to its meters.
		if (west && !gear && !stop) { if (hash2(i, 13, 60) < 0.006 && !tx_(tx)) parts.push('line_weather'); else if (hash2(i, 14, 60) < 0.02) parts.push('line_radio'); }
		// A pole that was replaced, and the old one still there for the telephone company to move its cables.
		const beside = add([x, z], mul(right(f), 0.62)), plain = !gear && !has(HIGH) && !stop && !has(ROLE.light);
		if (!west && plain && own > 0.955 && room(beside, 1.4, e, 'pole_stub', f, [x, z], [x, z])) parts.push('pole_stub');
		rig.push(number(rigs, known, rigOf(kind, parts, west ? [[7.2, 0.026], [6.8, 0.016]] : [[7.2, 0.029], [6.8, 0.020]], more)));
		set.push(number(sets, seen, parts.map(name)));
		// No tree grew plumb: the foot is a little off, and the top, which holds the wires, is where it belongs. Pipes on a pole keep it straight.
		const a = other * Math.PI * 2, lean = gear || has(HIGH) || model.startsWith('pole_metal') ? 0 : 0.02 + 0.09 * hash2(i, 5, 59), off = lean && hides([x, z], 0.15 + lean) ? 0 : lean;
		for (const k of parts) put(k, [x, z], y, f, 1, [1, 1, 1], 1, undefined, k === 'line_arm' || k === 'pole_stub' ? [0, 0] : [Math.cos(a) * off, Math.sin(a) * off]);
		if (stop) {
			// The wire that holds it back, where its anchor is in nobody's way.
			const p = add([x, z], mul(right(f), stop === 'a' ? -4.1 : 4.1)), r = right(f), s = stop === 'a' ? -1 : 1;
			if (room(p, 1.5, e, 'line_guy', [r[0] * s, r[1] * s], p, [x, z])) { put('line_guy', p, y, [r[0] * s, r[1] * s]); count.line_guy = (count.line_guy || 0) + 1; }
		}
	}
	G.look = { names, sets, set, rigs, rig, sag: SAG, under: [], gaps: [], alone: [], bare: [], buried: [] };
	log(`poles: ${Object.entries(count).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${v} ${k}`).join(', ')}`);
}
const tx_ = (t) => t >= 0;

/** Every wire of a map as the game draws it, one after the other: {a, b, deep, what, span or drop, w}. */
export function* wires(G) {
	const L = G.look, R = (i) => L.rigs[L.rig[i]], S = L.sag, three = (i) => R(i).hot.length === 3, under = new Set(L.under), gaps = new Set(L.gaps), bare = new Set(L.bare), alone = new Set(L.alone), buried = new Set(L.buried);
	const one = (what, w, sag, a, b, more) => ({ a, b, deep: hangs(sag, a, b), what, w, ...more });
	function* span(i, j, more) {
		const p = R(i), q = R(j), all = three(i) && three(j), h = (k, r) => (all ? r.hot : [r.hot[r.hot.length === 3 ? 1 : 0]]).map((v) => on(G, k, v)), a = h(i, p), b = h(j, q);
		if (all && front(G, i)[0] * front(G, j)[0] + front(G, i)[1] * front(G, j)[1] < -0.3) b.reverse();
		for (const k in a) yield one('high', 0.011, p.strand && q.strand ? S.strand : S.hot, a[k], b[k], more);
		if (p.strand && q.strand) yield one('strand', 0.008, S.strand, on(G, i, p.strand), on(G, j, q.strand), more);
		if (alone.has(more.span)) return;
		yield one('neutral', 0.009, S.low, on(G, i, p.neutral), on(G, j, q.neutral), more);
		yield one('house', 0.02, S.low, on(G, i, p.house), on(G, j, q.house), more);
		if (p.more && q.more && !bare.has(more.span ?? -1 - more.from)) for (const k in p.more) yield one('open', 0.007, S.low, on(G, i, p.more[k]), on(G, j, q.more[k]), more);
		if (!(more.span !== undefined ? under.has(more.span) : gaps.has(more.from))) for (const k in p.phone) yield one('phone', p.phone[k][3], S.phone, on(G, i, p.phone[k]), on(G, j, q.phone[k]), more);
	}
	for (let i = 0; i < G.poles.length / POLE; i++) if (G.poles[i * POLE + 9] >= 0) yield* span(i, G.poles[i * POLE + 9], { from: i });
	for (let k = 0; k < G.spans.length / 2; k++) yield* span(G.spans[k * 2], G.spans[k * 2 + 1], { span: k });
	for (let k = 0; k < G.drops.length / 4; k++) if (!buried.has(k)) yield one('drop', 0.018, S.drop, on(G, G.drops[k * 4], R(G.drops[k * 4]).house), G.drops.slice(k * 4 + 1, k * 4 + 4), { drop: k });
}

const TALL = { tree_pine: 13, tree_palm_tall_a: 17, tree_palm_tall_b: 13, tree_palm_date: 8.4 };
/** What a wire may not go through, found by its place: arms and poles of signals, trunks, street lights and walls. */
export function obstacles(squares, signals) {
	const cells = new Map(), C = 20, key = (x, z) => Math.floor(x / C) * 100003 + Math.floor(z / C);
	const file = (o, x0, z0, x1, z1) => { for (let i = Math.floor(x0 / C); i <= Math.floor(x1 / C); i++) for (let j = Math.floor(z0 / C); j <= Math.floor(z1 / C); j++) { const k = i * 100003 + j; (cells.get(k) || cells.set(k, []).get(k)).push(o); } };
	const post = (what, a, b, r, tree) => file({ what, a, b, r, tree }, Math.min(a[0], b[0]) - 1, Math.min(a[2], b[2]) - 1, Math.max(a[0], b[0]) + 1, Math.max(a[2], b[2]) + 1);
	for (const s of signals) for (const q of s.poles) {
		const [x, y, z] = q.p;
		post('signal pole', q.p, [x, y + (q.kind === 'mast' ? (s.style === 'ornamental' ? 7.7 : q.lum ? (s.style === 'west' ? 10.7 : 9.6) : q.h) : q.kind === 'strain' ? 9.1 : 4.3), z], 0.17);
		for (const a of q.arms) post('signal arm', [x, y + a.y, z], [x + a.dir[0] * a.len, y + a.y + 0.6, z + a.dir[1] * a.len], 0.55);
	}
	for (const { inst, boxes } of squares) {
		for (const [name, v] of Object.entries(inst)) for (let i = 0; i < v.length; i += 16) {
			const x = v[i + 3], y = v[i + 7], z = v[i + 11];
			if (name.startsWith('tree_')) post('trunk', [x, y, z], [x, y + (TALL[name] || 3.6) * v[i + 5], z], 0.17, name);
			else if (name === 'light_cobra') { post('street light', [x, y, z], [x, y + 9.1, z], 0.09); post('street light', [x, y + 8.8, z], [x - v[i + 2] * 3.1, y + 9.35, z - v[i + 10] * 3.1], 0.12); }
			else if (name === 'pole_steel') post('steel pole', [x, y, z], [x, y + 20, z], 0.36);
		}
		for (let i = 0; i < boxes.length; i += 7) if (boxes[i + 3] > 0.5 && boxes[i + 5] > 0.5) {
			const [x, y, z, hw, hh, hd, yaw] = boxes.slice(i, i + 7), r = Math.hypot(hw, hd);
			file({ what: 'wall', m: [x, y, z], h: [hw, hh, hd], c: Math.cos(yaw), s: Math.sin(yaw) }, x - r, z - r, x + r, z + r);
		}
	}
	/** What a wire goes through, or ''. A drop may touch the house that it ends at. A tree in `cut` is no longer there. */
	return (w, cut) => {
		const long = Math.hypot(w.a[0] - w.b[0], w.a[2] - w.b[2]), n = Math.max(4, Math.ceil(long / 0.35));
		for (let i = 0; i <= n; i++) {
			const t = i / n, p = [0, 1, 2].map((k) => w.a[k] + (w.b[k] - w.a[k]) * t);
			p[1] -= 4 * w.deep * t * (1 - t);
			if (w.what === 'drop' && t > 0.93) break;
			for (const o of cells.get(key(p[0], p[2])) || []) {
				if (o.a) {
					const d = [0, 1, 2].map((k) => o.b[k] - o.a[k]), l = d[0] ** 2 + d[1] ** 2 + d[2] ** 2, u = l ? Math.max(0, Math.min(1, ((p[0] - o.a[0]) * d[0] + (p[1] - o.a[1]) * d[1] + (p[2] - o.a[2]) * d[2]) / l)) : 0;
					if (Math.hypot(...p.map((v, k) => v - o.a[k] - d[k] * u)) < o.r + w.w && !cut?.has(o)) { if (cut) cut.last = o; return o.what; }
				} else {
					const x = p[0] - o.m[0], z = p[2] - o.m[2];
					if (Math.abs(p[1] - o.m[1]) < o.h[1] && Math.abs(x * o.c - z * o.s) < o.h[0] && Math.abs(x * o.s + z * o.c) < o.h[2]) return o.what;
				}
			}
		}
		return '';
	};
}

/** Once everything stands: whatever a wire would go through, it goes round, or under the ground. */
export function clearWires({ G, squares, signals, put, log }) {
	const L = G.look, hits = obstacles(squares(), signals), R = (i) => L.rigs[L.rig[i]], cells = new Map(), key = (x, z) => Math.floor(x / 50) * 100003 + Math.floor(z / 50), done = new Set(), left = {}, cut = new Set();
	for (let i = 0; i < G.poles.length / POLE; i++) { const p = at(G, i), k = key(p[0], p[2]); (cells.get(k) || cells.set(k, []).get(k)).push(i); }
	let moved = 0;
	for (const w of [...wires(G)]) {
		const what = hits(w, cut);
		if (!what) continue;
		if (what === 'trunk' && !['drop', 'open'].includes(w.what)) {
			// Nobody lets a tree grow into the lines of its street.
			for (let k = 0; k < 9 && hits(w, cut) === 'trunk'; k++) cut.add(cut.last);
			if (!hits(w, cut)) continue;
		}
		if (w.what === 'open') { L.bare.push(w.span ?? -1 - w.from); continue; }
		if (what === 'wall' && ['neutral', 'house'].includes(w.what) && w.span !== undefined) {
			// The others of this span pass over the corner of a building.
			if (!L.alone.includes(w.span)) L.alone.push(w.span);
			if (!L.under.includes(w.span)) L.under.push(w.span);
			for (const i of [G.spans[w.span * 2], G.spans[w.span * 2 + 1]]) if (!done.has(i)) { done.add(i); const p = at(G, i); put('line_conduit', [p[0], p[2]], p[1], front(G, i)); }
			continue;
		}
		if (w.what === 'phone') {
			const [list, id] = w.span !== undefined ? [L.under, w.span] : [L.gaps, w.from];
			if (list.includes(id)) continue;
			list.push(id);
			for (const i of w.span !== undefined ? [G.spans[id * 2], G.spans[id * 2 + 1]] : [id, G.poles[id * POLE + 9]]) if (!done.has(i)) { done.add(i); const p = at(G, i); put('line_conduit', [p[0], p[2]], p[1], front(G, i)); }
		} else if (w.what === 'drop') {
			// From another pole within reach, the nearest that has a free way.
			const [x, , z] = w.b, near = [];
			for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) for (const k of cells.get(key(x + i * 50, z + j * 50)) || []) { const p = at(G, k), d = dist([p[0], p[2]], [x, z]); if (d < 48) near.push([d, k]); }
			const free = near.sort((a, b) => a[0] - b[0]).find(([, k]) => { const a = on(G, k, R(k).house); return !hits({ ...w, a, deep: hangs(L.sag.drop, a, w.b) }, cut); });
			if (free) { G.drops[w.drop * 4] = free[1]; moved++; } else L.buried.push(w.drop);
		} else left[`${w.what} through a ${what}`] = (left[`${w.what} through a ${what}`] || 0) + 1;
	}
	const gone = (x, z) => [...cut].some((o) => Math.abs(o.a[0] - x) < 0.01 && Math.abs(o.a[2] - z) < 0.01);
	if (cut.size) for (const c of squares()) {
		for (const name in c.inst) if (name.startsWith('tree_')) { const v = c.inst[name], keep = []; for (let i = 0; i < v.length; i += 16) if (!gone(v[i + 3], v[i + 11])) keep.push(...v.slice(i, i + 16)); if (keep.length < v.length) c.inst[name] = keep; }
		if (c.far.trees) c.far.trees = c.far.trees.filter((q) => !gone(q[0], q[1]));
	}
	log(`wires: ${cut.size} trees make room, the telephone goes under ${L.under.length} corners and ${L.gaps.length} other places, ${L.alone.length} spans have only their high wires over a house, ${moved} houses get theirs from another pole and ${L.buried.length} from under the ground; ${JSON.stringify(left)}`);
	return left;
}
