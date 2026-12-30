// Which signals let people walk a few seconds before the cars beside them go: a leading pedestrian interval. It takes a
// newer signal, whose buttons can speak, for who listens for the traffic would never know of it. Beside a school or a hospital
// each of those has one, then most of downtown, and some where many cross. The map says so with `lead` on a phase, in seconds.
// The choice goes by the number of the signal. All of it is done when everything else stands, so that nothing moves for it:
// saved games know a hydrant by its number.
import { add, dot, hash2, mul, norm, right, sub } from './util.mjs';
import { buttonAt, buttonOk } from './mutcd.mjs';

const FT = 0.3048, NEAR = 260;
/** Out of a hundred newer signals, by district. Where few people walk there is none. */
const SHARE = { downtown: 0.7, mill: 0.7, urban: 0.35, retail: 0.3, office: 0.3, suburb: 0.15 };
const OPPOSITE = { 2: 6, 6: 2, 4: 8, 8: 4 };

/** How long, for a crosswalk so many metres long: 3 to 7 seconds, which is a lane at the least and about a quarter of the way. */
export const leadFor = (len) => Math.max(3, Math.min(7, Math.ceil(len / FT / 14)));

const flat = (p) => [p[0], p[2]], gap = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);

/**
 * Where the buttons of these phases go: [head, the place of a post for it, or null where the one it hangs on will do]. In
 * reach, beside its crosswalk and 10 ft from the next, or it could not speak. Null where there is no room for one of them.
 */
function buttons(s, n, phases, taken) {
	const mine = s.peds.filter((q) => phases.includes(q.phase)), out = [], at = s.peds.filter((q) => q.button && !mine.includes(q)).map((q) => flat(s.poles[q.pole].p));
	const good = (p, c, q) => { const [back, over] = buttonAt([p[0], 0, p[1]], c, q); return over >= 0.3 && buttonOk(back, over, c) && at.every((o) => gap(o, p) >= 3.1); };
	for (const q of mine) {
		const c = s.crosswalks.find((w) => w.leg === q.leg), own = flat(s.poles[q.pole].p);
		if (good(own, c, q)) { at.push(own); out.push([q, null]); continue; }
		const [end] = q.face[0] * (c.b[0] - c.a[0]) + q.face[1] * (c.b[2] - c.a[2]) > 0 ? [c.a] : [c.b], away = n.legs[q.leg].d;
		const inWay = (p) => s.crosswalks.some((w) => { const f = norm(sub(flat(w.b), flat(w.a))); return [w.a, w.b].some((e) => { const x = sub(p, flat(e)); return Math.abs(dot(x, f)) < 3 && Math.abs(x[0] * f[1] - x[1] * f[0]) < w.w / 2 + 0.05; }); });
		const spot = [1.3, 1.7, 1, 2.2, 2.7].flatMap((b) => [0.3, 0.7, 1.2].flatMap((o) => [1, -1].map((k) => add(add(flat(end), mul(q.face, -b)), mul(away, k * (c.w / 2 + o)))))).find((p) => good(p, c, q) && !inWay(p) && !taken(p, 0.6));
		if (!spot) return null;
		at.push(spot);
		out.push([q, spot]);
	}
	return mine.length ? out : null;
}

const newer = (s) => s.era >= 0.5 && !['span', 'post'].includes(s.style) && s.cabinet.kind !== 'nema_m';

/** Puts them in, with the turns on red they forbid. `places` are [x, z] of schools and hospitals. Gives back [signal, the approaches that want a sign for it]. */
export function planLeads(signals, net, places, { ground, taken, keep }) {
	const out = [];
	for (const s of signals) {
		const n = net.nodes[s.node], close = places.some(([x, z]) => Math.hypot(s.p[0] - x, s.p[2] - z) < NEAR);
		// A left on the ball of a five-light head could go through the walk of those who start after it.
		if (n.crossing || !newer(s) || s.approaches.some((a) => a.left === 'doghouse')) continue;
		if (!close && hash2(s.id, 0, 4606) >= (SHARE[s.district] || 0)) continue;
		const signs = [];
		let any = false;
		for (const p of [2, 4]) {
			const both = [p, OPPOSITE[p]].filter((q) => s.phases[q]), over = s.crosswalks.filter((c) => both.includes(c.phase));
			const posts = buttons(s, n, both, taken);
			if (!posts) continue;
			any = true;
			for (const [q, spot] of posts) {
				q.button = true;
				if (!spot) continue;
				q.pole = s.poles.length;
				s.poles.push({ p: [spot[0], ground(spot) + 0.15, spot[1]].map((v) => Math.round(v * 100) / 100), kind: 'pedestal', corner: null, arms: [], extras: [] });
				keep(spot);
			}
			// Those who come the other way turn left over the same crosswalk, so both have the same, and wait together.
			for (const q of both) s.phases[q].lead = leadFor(Math.max(...over.map((c) => c.len)));
			for (const ap of s.approaches) {
				if (!both.includes(ap.phase) || ap.ntor || !ap.moves.includes('R') || !over.some((c) => c.leg === n.legs[ap.leg].moves.R && c.phase === ap.phase)) continue;
				ap.ntor = true;
				signs.push(ap);
			}
		}
		if (any) out.push([s, signs]);
	}
	return out;
}

/** NO TURN ON RED for those approaches, on posts of their own. Round whatever stands there. */
export function postSigns(leads, { net, width, roadY, KERB, inSight, plain, watch, put, label, taken, keep }) {
	let n = 0;
	const none = [];
	for (const [s, signs] of leads) for (const ap of signs) {
		const l = net.nodes[s.node].legs[ap.leg], e = l.e, g = l.end === 1 ? 1 : -1, { stop, xw } = e.ends[l.end];
		const spots = [0.62, 0.9, 0.45, 1.3].flatMap((back) => [0.6, 2, -0.8, 3.4, 4.8, -2.2, 6.2, 8, 10].map((d) => [back, d]));
		const free = spots.map(([back, d]) => {
			const at = l.end === 1 ? e.len - stop - d : stop + d, p = add(e.path.at(at), mul(right(e.path.dir(at)), g * (width(e, at, g) + back)));
			return [p, at, roadY(p) + (e.rural ? 0 : KERB), mul(e.path.dir(at), -g), stop + d];
		}).filter(([p, at, y, f, in_]) => !(xw && in_ > xw[0] - 0.4 && in_ < xw[1] + 0.4) && !taken(p, 0.7) && !(e.drives || []).some((d) => d.side === g && Math.abs(d.s - at) < d.hw + 0.8) && inSight(p, y, f));
		// Where its drivers see it all the way, if there is such a place.
		const found = free.find(([p, , y, f]) => plain(p, y, f)) || free[0];
		if (!found) { none.push(`${s.name}, ${ap.bound}`); continue; }
		const [p, , y, f] = found;
		put('sign_post', p, y, f);
		label(p, y + 2.53, f, 'NTOR');
		watch(p, y, f, `R10-11 at ${s.name}, ${ap.bound}`);
		keep(p);
		n++;
	}
	return [n, none];
}
