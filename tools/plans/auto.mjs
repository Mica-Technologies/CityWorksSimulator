// Draws a building from its rooms and doors alone: the walls between them, windows where a room
// meets the weather, and the alarms, exits and emergency lights such a building has to have.
import { Building, r2 } from './lib.mjs';

const EPS = 0.01, key = (v) => Math.round(v * 100);

/** rooms: { name: [x0, z0, x1, z1, options] }. doors: [x, z, width, type, extra]. open: pairs of rooms with no wall between. */
export function level(b, y, height, { rooms, doors = [], open = [], outside = 'brick', inside = {}, windows = true, tall = 0, voids = [], seed = 1 }) {
	const g = b.floor(y, height), R = Object.entries(rooms).map(([name, [x0, z0, x1, z1, o = {}]]) => ({ name, r: [x0, z0, x1, z1], o }));
	for (const q of R) { const { win, ...o } = q.o; g.room(q.name, q.r, { floor: 'vct', ceiling_height: Math.min(3, height - 0.4), ...o }); }
	const at = (x, z) => R.find((q) => x > q.r[0] && x < q.r[2] && z > q.r[1] && z < q.r[3]);
	const isOpen = (p, q) => p && q && (open.some(([m, n]) => (m === p.name && n === q.name) || (m === q.name && n === p.name)));
	const left = doors.map((d) => ({ d, done: false })), walls = [];
	for (const v of [true, false]) {
		// Every line a room's side lies on, cut where rooms begin and end.
		const lines = new Map();
		for (const q of R) for (const c of v ? [q.r[0], q.r[2]] : [q.r[1], q.r[3]]) lines.set(key(c), c);
		for (const c of lines.values()) {
			const cuts = [...new Set(R.flatMap((q) => v ? [q.r[1], q.r[3]] : [q.r[0], q.r[2]]).map(key))].sort((p, q) => p - q).map((k) => k / 100);
			let run = null;
			const flush = () => { if (run) walls.push(run); run = null; };
			for (let i = 0; i + 1 < cuts.length; i++) {
				const m = (cuts[i] + cuts[i + 1]) / 2, p = v ? at(c - EPS * 3, m) : at(m, c - EPS * 3), q = v ? at(c + EPS * 3, m) : at(m, c + EPS * 3);
				if ((!p && !q) || p === q || isOpen(p, q)) { flush(); continue; }
				const ext = !p || !q, high = Math.max(height, ...[p, q].map((t) => t?.o.ceiling === 'none' && t.o.ceiling_height ? t.o.ceiling_height : 0));
				const hollow = ext && voids.some((w) => m > w[v ? 1 : 0] && m < w[v ? 3 : 2] && c > w[v ? 0 : 1] - EPS && c < w[v ? 2 : 3] + EPS);
				const surface = [p, q].map((t) => t && inside[t.name]).find(Boolean) || ([p, q].some((t) => t && (t.o.floor === 'concrete' || t.o.ceiling === 'none')) ? 'block' : null);
				if (run && run.ext === ext && run.high === high && run.surface === surface && run.hollow === hollow) { run.b = cuts[i + 1]; run.sides.push([cuts[i], cuts[i + 1], p || q]); }
				else { flush(); run = { v, c, a: cuts[i], b: cuts[i + 1], ext, high, surface, hollow, sides: [[cuts[i], cuts[i + 1], p || q]] }; }
			}
			flush();
		}
	}
	const exits = [];
	for (const w of walls) {
		const ops = [];
		for (const l of left) {
			const [x, z, width, type = 'door', extra = {}] = l.d, along = w.v ? z : x, off = w.v ? x : z;
			if (l.done || (extra.wall && extra.wall !== (w.v ? 'v' : 'h')) || Math.abs(off - w.c) > 0.06 || along - width / 2 < w.a - EPS || along + width / 2 > w.b + EPS) continue;
			l.done = true;
			const { wall, exit, ...rest } = extra;
			ops.push([along - w.a, width, type, rest]);
			if (w.ext && !w.hollow && ['door', 'glassdoor'].includes(type) && exit !== false) exits.push({ w, along, room: w.v ? at(w.c - 0.1, along) || at(w.c + 0.1, along) : at(along, w.c - 0.1) || at(along, w.c + 0.1) });
		}
		if (w.ext && windows && !w.hollow) for (const [a, c, room] of w.sides) {
			const spec = room.o.win ?? (room.o.ceiling === 'none' || /elect|closet|stair|store|rest|cell|lock|evid|shower/i.test(room.name) ? null : [1.8, 0.9, 2.3]);
			if (!spec) continue;
			const [ww, sill, top] = spec, n = Math.floor((c - a - 0.7) / (ww + 1.1));
			for (let i = 0; i < n; i++) {
				const m = a + (c - a) * (i + 0.5) / n - w.a;
				if (ops.every((o) => Math.abs(o[0] - m) > (o[1] + ww) / 2 + 0.25)) ops.push([m, ww, 'window', { sill, h: top }]);
			}
		}
		const o = { ...(w.hollow ? { outside: 'block' } : w.ext ? { exterior: true, outside } : {}), ...(w.high > height ? { height: w.high } : {}), ...(w.surface ? { surface: w.surface } : {}) };
		g.wall(w.v ? [w.c, w.a] : [w.a, w.c], w.v ? [w.c, w.b] : [w.b, w.c], ops, o);
		w.ops = ops;
	}
	for (const l of left) if (!l.done) throw new Error(`${b.m.name}: no wall for the door at ${l.d}`);
	return { g, R, walls, exits, at };
}

/** The fire alarm, sprinklers, exit signs and emergency lights of a level drawn above. */
export function protect(b, L, { pull = 'pull_crossbar', horn = 'c49_hornstrobe_red', white = 'c49_hornstrobe_white', B, heat = /kitchen|garage|bay|gear|elect|plant|shop|radio works|store|cover/i } = {}) {
	const { g, R, walls, exits } = L;
	const free = (q, side, m, room = 0.7) => walls.every((w) => {
		const c = { n: q.r[1], s: q.r[3], w: q.r[0], e: q.r[2] }[side], v = side === 'e' || side === 'w';
		return w.v !== v || Math.abs(w.c - c) > 0.05 || w.ops.every((o) => Math.abs(w.a + o[0] - m) > o[1] / 2 + room);
	});
	const spot = (q, sides, from = 0.5) => {
		for (const side of sides) {
			const v = side === 'e' || side === 'w', a = v ? q.r[1] : q.r[0], c = v ? q.r[3] : q.r[2];
			for (const t of [from, 0.35, 0.65, 0.2, 0.8, 0.5]) { const m = a + (c - a) * t; if (m > a + 0.4 && m < c - 0.4 && free(q, side, m, 0.35)) return [side, m]; }
		}
		return null;
	};
	for (const q of R) {
		const w = q.r[2] - q.r[0], d = q.r[3] - q.r[1], x = (q.r[0] + q.r[2]) / 2, z = (q.r[1] + q.r[3]) / 2, big = w * d;
		if (big < 2.5) continue;
		const top = g.ceil(q.name) - g.y;
		// The foot of an open stair has the flight over it: its head and detector are at the top.
		const foot = q.o.ceiling === 'none' && /^Stair/.test(q.name) && q.o.floor !== 'none';
		const id = heat.test(q.name) ? 'heat_ts56' : 'smoke_trivant', gap = id === 'heat_ts56' ? 7 : 8.5;
		if (!foot) g.spread(id, q.name, Math.max(1, Math.ceil(w / gap)), Math.max(1, Math.ceil(d / gap)));
		if (!foot && !/elect/i.test(q.name)) g.sprinklers('sprinkler_pendant_white', q.name, 3.9);
		if (big > 9 && !/closet|store/i.test(q.name)) {
			const s = spot(q, w > d ? ['n', 's', 'e', 'w'] : ['e', 'w', 'n', 's'], 0.42);
			if (s) g.side(big > 60 || /hall|corridor|bay/i.test(q.name) ? horn : white, q.name, s[0], s[1], 2.2);
		}
		if (big > 24 || /hall|corridor|stair|passage/i.test(q.name)) {
			const s = spot(q, w > d ? ['s', 'n', 'w', 'e'] : ['w', 'e', 's', 'n'], 0.3);
			if (s) g.side('emergency_light_twin_head_white', q.name, s[0], s[1], Math.min(3.6, top - 0.5));
		}
	}
	for (const { w, along, room } of exits) {
		const side = w.v ? (room.r[0] > w.c - 0.1 && room.r[0] < w.c + 0.1 ? 'w' : 'e') : (Math.abs(room.r[1] - w.c) < 0.1 ? 'n' : 's');
		g.side('exit_edge', room.name, side, along, 2.6);
		const a = w.v ? room.r[1] : room.r[0], c = w.v ? room.r[3] : room.r[2];
		const m = [1.25, -1.25, 1.6, -1.6, 2.4, -2.4].map((k) => along + k).find((k) => k > a + 0.25 && k < c - 0.25 && free(room, side, k, 0.18));
		if (m !== undefined) g.side(pull, room.name, side, m, 1.1);
	}
}

/** The risers, the panel and the outside parts, once to a building. */
export function plant(b, L, { panel, annunciator, riser, B, face = 's', fdc, bell = fdc - 1.4 }) {
	const [pr, ps, pm] = panel;
	L.g.side('panel_vx', pr, ps, pm, 1.5);
	if (annunciator) L.g.side('remote_annunciator', ...annunciator, 1.5);
	const [x, z] = riser;
	b.dev('sprinkler_alarm_valve', x, L.g.y, z, 'up');
	b.dev('osy_gate_valve', x, L.g.y, r2(z + 0.8), 'up');
	L.g.outside('fdc_brass', B, face, fdc, 0.8);
	L.g.outside('fdc_sign', B, face, fdc, 1.7);
	L.g.outside('water_motor_gong', B, face, fdc + 1, 2.8);
	L.g.outside('c49_outdoor_red', B, face, bell, 2.8);
}

export { Building };
