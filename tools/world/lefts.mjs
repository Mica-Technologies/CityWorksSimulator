// Which signals give left turns only a green arrow, and which let them go through gaps as well. By itself a map has the rule in
// network.mjs. One that says `lefts: { protected: 0.5 }` has that share of its signals protected only: first where the road asks
// for it, and then by the place itself, so that every build chooses the same ones. One signal has one kind, on all its phased lefts.
import { designSignal } from './network.mjs';
import { add, clamp, dist, hash2, mul } from './util.mjs';

const FAST = 'cars come at 45 mph or more';
const FT = 0.3048, EYE = 1.08;       // how high a driver's eye is, and what he has to see of the car that comes

/** How far off a driver who turns left has to see one that comes, in metres: 5.5 seconds of its way, and half a second for each lane more. */
export const sightFor = (mph, lanes) => mph * 1.46667 * (5.5 + 0.5 * (lanes - 1)) * FT;

/** How many metres of the street ahead can be seen from the junction, up to `far`: a crest hides it, and so does a bend, past `side` metres of open ground. */
export function seen(leg, ground, far, side = 9) {
	const at = (d) => leg.e.path.at(leg.end === 0 ? d : leg.e.len - d), most = Math.min(far, leg.e.len - 1), pts = [];
	for (let d = 0; d <= most; d += 4) { const p = at(d); pts.push([p, ground(p)]); }
	const [p0, y0] = pts[0];
	for (let i = 2; i < pts.length; i++) {
		const [p, y] = pts[i], D = dist(p, p0);
		for (let k = 1; k < i; k++) {
			const [q, h] = pts[k], t = k / i, on = add(mul(p0, 1 - t), mul(p, t));
			if (h > y0 + EYE + (y - y0) * t || (D > 1 && dist(q, on) > side)) return i * 4;
		}
	}
	return most >= leg.e.len - 1 ? Infinity : far;
}

/** Why the lefts of a signal should have a green of their own only: [points, reason]. `s` is its design, `n` its node. */
export function reasons(s, n, ground, rail = null) {
	const out = new Map(), say = (points, why) => { if (points > (out.get(why) || 0)) out.set(why, points); };
	for (const ap of s.approaches) {
		if (!ap.leftPhase) continue;
		const l = n.legs[ap.leg], opp = n.legs[l.moves.T], lanes = opp.e.lanes[opp.dirIn].filter((L) => L.mv.includes('T')).length, to = l.moves.L;
		if (ap.lanes.filter((L) => L.mv === 'L').length > 1 || (l.e.sec.median && (opp.e.sec.n > 2 || l.e.sec.n > 2))) say(100, 'two turn lanes, or a wide median street');
		if (opp.e.sec.mph >= 45) say(5, FAST);
		else if (opp.e.sec.mph >= 40) say(3, 'cars come at 40 mph');
		if (lanes >= 3) say(4, 'three lanes to cross');
		const need = sightFor(opp.e.sec.mph, lanes);
		if (seen(opp, ground, need) < need) say(4, 'a bend or a crest hides who comes');
		if (s.phases[ap.phase].width >= 110) say(2, 'a wide junction');
		if (to !== undefined && ['downtown', 'mill'].includes(s.district) && s.crosswalks.some((c) => c.leg === to)) say(2, 'a busy crosswalk beside the turn');
		if (rail && Math.abs(rail(n.p[1]) - n.p[0]) < 75 && to !== undefined && Math.abs(n.legs[to].d[0]) > 0.7) say(4, 'a railroad close by');
	}
	return [...out].map(([why, points]) => [points, why]).sort((a, b) => b[0] - a[0]);
}

/** Settles it for every signal with a phase for lefts: `node.lefts` is 'protected' or 'permissive', and is left out elsewhere. */
export function chooseLefts(net, ground, share, { rail = null, arrows = {} } = {}) {
	const all = [];
	for (const n of net.signals) {
		// Whether there is a phase does not hang on chance, so any throw of the dice will do here.
		const s = designSignal(n, net, ground, () => 0.5);
		if (arrows[s.name]) n.arrow = arrows[s.name];
		if (!s.approaches.some((a) => a.leftPhase)) continue;
		const why = reasons(s, n, ground, rail);
		all.push({ n, district: s.district, name: s.name, why, points: why.reduce((t, w) => t + w[0], 0), chance: hash2(Math.round(n.p[0]), Math.round(n.p[1]), 503) });
	}
	const near = (a) => all.filter((b) => b !== a).sort((x, y) => dist(x.n.p, a.n.p) - dist(y.n.p, a.n.p)).slice(0, 4);
	for (const a of all) { a.near = near(a); a.on = a.points >= 100; }
	// Each district has about the share by itself, so that neither kind keeps to one part of the town: more where cars are fast,
	// less where they are slow. That comes to the share for the whole of it.
	const fast = (l) => l.filter((a) => a.why.some((w) => w[1] === FAST)).length / l.length, usual = fast(all);
	for (const d of [...new Set(all.map((a) => a.district))].sort()) {
		const list = all.filter((a) => a.district === d), want = Math.round(list.length * clamp(share + (fast(list) - usual) * 0.35, share - 0.1, share + 0.15));
		while (list.filter((a) => a.on).length < want) {
			// The strongest reason first. Between those that are much alike, one whose neighbours are the other kind.
			const worth = (a) => a.points - a.near.filter((b) => b.on).length * 0.9 + a.chance;
			list.filter((a) => !a.on).reduce((x, y) => (worth(y) > worth(x) ? y : x)).on = true;
		}
	}
	for (const a of all) a.n.lefts = a.on ? 'protected' : 'permissive';
	return all;
}
