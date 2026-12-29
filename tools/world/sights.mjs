// Moves a signal head along its arm where one of another arm hangs in the way of the drivers it is for. Two left-turn heads
// that face each other over one line do that: from 40 m on, the near one covers the far one. A hand or two aside is enough.
// The same is looked at in the game, with the heads as they are drawn: _seen() in looks_test.gd. Change both together.
import { headAt, SIZE } from './mutcd.mjs';

const BACKS = [2, 15, 40, 90], EYE = 1.15, ASIDE = Math.cos(20 * Math.PI / 180), NEAR = 12;
const SECTION = 0.337, STEPS = [0, 0.15, -0.15, 0.25, -0.25, 0.35, -0.35, 0.5, -0.5, 0.75, -0.75, 1, -1, 1.3, -1.3];
/** Least room between the middles of two heads on an arm, and from the last to the end of it, which grows with it. */
const APART = 2.44, END = 0.6;

/** Where a head on an arm hangs, as SiteView does it: its middle, and which way its drivers go. */
function hung(sig, q) {
	const [x, z, y0] = headAt(sig, q), foot = sig.poles[q.pole].p[1], arm = sig.poles[q.pole].arms[q.arm];
	let y = y0;
	if (sig.style === 'ornamental') { const f = Math.max(0, Math.min(1, q.u / Math.min(arm.len, 3.2))); y = arm.y - 1.35 * (1 - f) ** 2 - 0.1 * (1 - q.u / arm.len); }
	return { at: [x - q.h[0] * 0.3, foot + y, z - q.h[1] * 0.3], h: q.h, type: q.type };
}

/** Whether the line from a to b goes through a head: its housing and visors, and its plate. Kept a little wider than drawn. */
function through(a, b, f) {
	const [w, t] = f.type === 'doghouse' ? [0.345, 0.52] : [0.175, f.type === 'fya4' ? 0.69 : 0.52], across = [f.h[1], -f.h[0]];
	const inside = (mid, hw, hd, ht) => {
		let lo = 0, hi = 1;
		const rel = (p) => { const x = p[0] - f.at[0], z = p[2] - f.at[2]; return [x * across[0] + z * across[1], x * f.h[0] + z * f.h[1] - mid, p[1] - f.at[1]]; }, p = rel(a), q = rel(b);
		for (const [i, half] of [[0, hw], [1, hd], [2, ht]]) {
			const d = q[i] - p[i];
			if (Math.abs(d) < 1e-9) { if (Math.abs(p[i]) > half) return false; continue; }
			const s = (-half - p[i]) / d, e = (half - p[i]) / d;
			lo = Math.max(lo, Math.min(s, e)); hi = Math.min(hi, Math.max(s, e));
		}
		return lo < hi;
	};
	return inside(-0.06, w + 0.03, 0.26, t + 0.02) || inside(0.022, w + 0.157, 0.02, t + 0.145);
}

/** [how many looks at the heads on arms are blocked, the heads that are covered or cover] */
export function blocked(sig) {
	const arms = sig.heads.filter((q) => q.mount === 'arm'), all = new Map(arms.map((q) => [q, hung(sig, q)])), about = new Set();
	let n = 0;
	for (const [q, f] of all) for (const ap of sig.approaches) {
		if (ap.leg !== q.leg) continue;
		const h = ap.heading, near = [...all].filter(([o, g]) => o !== q && Math.hypot(...g.at.map((v, i) => v - f.at[i])) < NEAR);
		for (const lane of ap.lanes) for (const back of BACKS) {
			const eye = [ap.stop[0] - h[0] * back - h[1] * lane.o, ap.stop[1] + EYE, ap.stop[2] - h[1] * back + h[0] * lane.o];
			const dx = eye[0] - f.at[0], dz = eye[2] - f.at[2];
			if (-(dx * f.h[0] + dz * f.h[1]) / Math.hypot(dx, dz) < ASIDE) continue;
			const tall = SIZE[q.type][0] > 1.5 ? 4 : 3, lens = Array.from({ length: tall }, (_, i) => ((tall - 1) / 2 - i) * SECTION);
			const over = new Set();
			const hidden = lens.some((dy) => [[0, 0], [0.075, 0], [-0.075, 0], [0, 0.075], [0, -0.075]].filter(([cx, cy]) => {
				const at = [f.at[0] + f.h[1] * cx - f.h[0] * 0.022, f.at[1] + dy + cy, f.at[2] - f.h[0] * cx - f.h[1] * 0.022];
				const by = near.filter(([, g]) => through(at, eye, g));
				for (const [o] of by) over.add(o);
				return by.length;
			}).length > 2);
			if (hidden) { n++; about.add(q); for (const o of over) about.add(o); }
		}
	}
	return [n, [...about]];
}

// Two short ways are better than one long one: a head stays over its lane.
const cost = (t) => t.reduce((a, s) => a + s * s, 0);

/** Moves the heads of a signal so that none covers another, as little as will do, and never into what `check` finds wrong. */
export function clearSights(sig, check) {
	const [was, about] = blocked(sig);
	if (!was) return 0;
	const arms = sig.heads.filter((q) => q.mount === 'arm'), from = new Map(arms.map((q) => [q, q.u])), armOf = (q) => sig.poles[q.pole].arms[q.arm], long = new Map(arms.map((q) => [armOf(q), armOf(q).len]));
	const rules = (l) => l.map((f) => `${f.level} ${f.rule}`).sort().join(), before = rules(check());
	const set = (to) => { for (const q of arms) q.u = to.get(q); for (const [a, l] of long) a.len = Math.round(Math.max(l, ...arms.filter((q) => armOf(q) === a).map((q) => q.u + END)) * 100) / 100; };
	/** The places after these heads went so far aside, each pushing along who would be too close. Null where one ends up in its pole. */
	const push = (move, t) => {
		const to = new Map(from);
		for (const [i, q] of move.entries()) {
			to.set(q, Math.round((to.get(q) + t[i]) * 100) / 100);
			const on = arms.filter((o) => armOf(o) === armOf(q)).sort((a, b) => from.get(a) - from.get(b)), k = on.indexOf(q);
			const room = (a, b) => Math.min(APART, Math.abs(from.get(a) - from.get(b)));
			for (let j = k + 1; j < on.length; j++) to.set(on[j], Math.round(Math.max(to.get(on[j]), to.get(on[j - 1]) + room(on[j], on[j - 1])) * 100) / 100);
			for (let j = k - 1; j >= 0; j--) to.set(on[j], Math.round(Math.min(to.get(on[j]), to.get(on[j + 1]) - room(on[j], on[j + 1])) * 100) / 100);
		}
		return arms.every((q) => to.get(q) === from.get(q) || Math.abs(to.get(q)) > 0.6 || Math.abs(to.get(q)) >= Math.abs(from.get(q))) ? to : null;
	};
	const sets = about.length > 3 ? about.flatMap((_, i) => about.slice(i + 1).flatMap((_, j) => about.slice(i + j + 2).map((c) => [about[i], about[i + j + 1], c]))) : [about];
	let best = was, keep = from, paid = Infinity;
	for (const move of sets) {
		const tries = move.reduce((l) => l.flatMap((t) => STEPS.map((s) => [...t, s])), [[]]).map((t) => [cost(t), t]).sort((a, b) => a[0] - b[0]);
		for (const [c, t] of tries) {
			if (best === 0 && c >= paid) break;
			const to = push(move, t);
			if (!to) continue;
			set(to);
			const n = blocked(sig)[0];
			if (n > best || (n === best && c >= paid) || rules(check()) !== before) continue;
			best = n; keep = to; paid = c;
		}
	}
	set(keep);
	return was - best;
}
