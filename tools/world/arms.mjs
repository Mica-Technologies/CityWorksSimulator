// Mast arms that reach their lanes from the left. The pole of an arm stands at the far right corner as a rule. Where a ramp or a
// divided street leaves a wide space there, the arm would run bare over all of it, while a pole on the other side stands right
// beside the lanes. Then the heads hang from that one: a second arm on a pole that is there already, or a pole of their own.
// Nothing else about the signal changes, and it has to pass everything that it did before.
//   node tools/world/arms.mjs <map folder> ...      looks through built maps, and fails where an arm is longer than it has to be
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { add, sub, mul, dot, dist, right } from './util.mjs';
import { check, headAt } from './mutcd.mjs';
import { packOf } from './rules.mjs';
import { blocked, clearSights } from './sights.mjs';

/** From how much bare arm before the first head on another place is looked for, how much shorter it has to be there, and how much bare
 *  arm is worth a mast in the median. */
export const BARE = 7, SAVES = 3.5, NOSE = 9;
/** As near as a head hangs to its pole and how far all of them may move along for that, and the end of the arm past the last. They may go
 *  farther where most of the arm is saved, if every lane that goes on still has one of them right over it. */
const FIRST = 0.9, ASIDE = 1.0, FARTHER = 2.8, OVER = 1.0, END = 0.6;
/** How far from the stop line a pole with heads this high may stand, and how much farther than the old one. */
const NEAR = 13.4, FAR = 54, BEYOND = 10;
const flat = (p) => [p[0], p[2]], round = (v) => Math.round(v * 100) / 100, round4 = (v) => Math.round(v * 10000) / 10000;

/** Least distance between two lines in the plan, and from a place to a line. */
const off = (p, [a, b]) => { const d = sub(b, a), k = Math.max(0, Math.min(1, dot(sub(p, a), d) / (dot(d, d) || 1))); return dist(p, add(a, mul(d, k))); };
const apart = (m, n) => {
	const side = (a, b, p) => Math.sign((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]));
	if (side(...m, n[0]) !== side(...m, n[1]) && side(...n, m[0]) !== side(...n, m[1])) return 0;
	return Math.min(off(m[0], n), off(m[1], n), off(n[0], m), off(n[1], m));
};
const line = (p, a) => [flat(p.p), add(flat(p.p), mul(a.dir, a.len))];
const hung = (sig, q) => { const [x, z] = headAt(sig, q); return [x - q.h[0] * 0.3, z - q.h[1] * 0.3]; };
const count = (found) => { const n = {}; for (const f of found) n[`${f.level} ${f.rule}`] = (n[`${f.level} ${f.rule}`] || 0) + 1; return n; };
const copy = (sig) => ({ ...sig, poles: sig.poles.map((p) => ({ ...p, arms: p.arms.map((a) => ({ ...a })), extras: [...p.extras] })), heads: sig.heads.map((q) => ({ ...q })), peds: sig.peds.map((q) => ({ ...q })), ...(sig.bikes && { bikes: sig.bikes.map((q) => ({ ...q })) }), was: { ...sig.was }, had: sig.had ?? sig.poles.length });

/** Whether an arm and its heads are clear of all the others, and a new pole of whatever stands or hangs there. */
function clear(sig, pole, arm, fresh) {
	const me = line(pole, arm), at = flat(pole.p), pi = sig.poles.indexOf(pole), ai = pole.arms.indexOf(arm);
	const mine = sig.heads.filter((q) => q.mount === 'arm' && q.pole === pi && q.arm === ai), rest = sig.heads.filter((q) => q.mount === 'arm' && !mine.includes(q));
	for (const p of sig.poles) for (const a of p.arms) {
		if (a === arm) continue;
		// Two on one pole at about a right angle, or on both sides of it.
		if (p === pole) { if (dot(a.dir, arm.dir) > 0.5) return false; continue; }
		if (apart(me, line(p, a)) < 0.8 || (fresh && off(at, line(p, a)) < 0.8)) return false;
		if (mine.some((q) => off(hung(sig, q), line(p, a)) < 0.9)) return false;
	}
	for (const p of sig.poles) if (p !== pole && (off(flat(p.p), me) < 0.6 && !['pedestal', 'post', 'bike'].includes(p.kind) || fresh && dist(flat(p.p), at) < 1.5)) return false;
	if (fresh) for (const c of [sig.cabinet, sig.cabinet && sig.cabinet.service && { p: sig.cabinet.service }]) if (c && dist(flat(c.p), at) < 1.8) return false;
	return rest.every((q) => off(hung(sig, q), me) >= (q.pole === pi ? 0.45 : 0.9) && mine.every((o) => dist(hung(sig, q), hung(sig, o)) >= 0.95));
}

/** The pole that an arm has left for `to`: what still hangs from it needs only a post, and one with nothing on it is taken away.
 *  `was` says which number a pole has now that had another, for what a career remembers of it. */
function leave(sig, pi, to) {
	const p = sig.poles[pi], holds = (l) => (l || []).some((q) => q.pole === pi);
	if (p.arms.length) return;
	p.extras = p.extras.filter((x) => x !== 'evp');
	delete p.h; delete p.lum;
	p.kind = sig.heads.some((q) => q.pole === pi && q.mount === 'post') ? 'post' : 'pedestal';
	if (p.kind === 'post' || holds(sig.peds) || holds(sig.bikes)) return;
	// The last one gets its number, so that all others keep theirs: the new pole, if there is one.
	const last = sig.poles.length - 1, end = sig.poles.pop(), now = (k) => (k === last ? pi : k);
	if (last !== pi) sig.poles[pi] = end;
	for (const l of [sig.heads, sig.peds, sig.bikes || []]) for (const q of l) q.pole = now(q.pole);
	for (const [k, v] of Object.entries(sig.was)) sig.was[k] = now(v);
	if (now(to) !== pi) sig.was[pi] = now(to);
	if (last < sig.had && last !== pi) sig.was[last] = pi;
}

/** The signal with the heads of one arm hung from a place where the arm is much shorter: { sig, was, len, bound }, or null where every arm is
 *  as good as it gets. `spots(ap)`: where one more pole could stand for an approach, each { p, corner, lum, bare }. */
export function shorter(sig, { pack = packOf(), spots = () => [] } = {}) {
	if (['span', 'post'].includes(sig.style)) return null;
	for (const [pi, p] of sig.poles.entries()) for (const [ai, a] of p.arms.entries()) {
		const mine = sig.heads.filter((q) => q.mount === 'arm' && q.pole === pi && q.arm === ai), bare = Math.min(...mine.map((q) => q.u)), ap = mine.length && sig.approaches.find((k) => k.leg === mine[0].leg);
		if (!ap || bare <= BARE) continue;
		const h = ap.heading, r = right(h), stop = flat(ap.stop), at = mine.map((q) => dot(sub(add(flat(p.p), mul(a.dir, q.u)), stop), r));
		const could = [], thru = ap.lanes.filter((l) => l.mv.includes('T'));
		const look = (q, d, more) => {
			const x = sub(flat(q.p), stop), on = dot(x, h), us = at.map((o) => (o - dot(x, r)) * d), least = Math.max(0, FIRST - Math.min(...us));
			if (on < NEAR || on > Math.min(FAR, dot(sub(flat(p.p), stop), h) + BEYOND)) return;
			// A little farther out may be clear of the heads of the other arm there.
			for (const by of least ? [least, least + 0.4, least + 0.8] : [0]) {
				const len = round(Math.max(3, Math.max(...us) + by + END));
				if (by > FARTHER || a.len - len < SAVES) return;
				if (by > ASIDE && !(len < a.len / 3 && thru.length && thru.every((l) => at.some((o) => Math.abs(o + by * d - l.o) < OVER)))) return;
				could.push({ ...more, d, us: us.map((u) => round(u + by)), len, cost: len + by * 2 + (more.spot ? 2 : 0) });
			}
		};
		sig.poles.forEach((q, qi) => { if (qi !== pi && q.kind === 'mast' && q.arms.length < 2) for (const d of [1, -1]) look(q, d, { qi }); });
		for (const spot of spots(ap)) if (bare > (spot.bare || BARE)) look(spot, 1, { spot });
		if (!could.length) continue;
		const before = count(check(sig, pack)), seen = blocked(sig)[0];
		for (const c of could.sort((x, y) => x.cost - y.cost)) {
			const s = copy(sig), old = s.poles[pi], arm = { ...s.poles[pi].arms[ai], dir: mul(r, c.d).map((v) => round4(v) + 0), len: c.len };
			delete arm.sign;
			if (c.spot) { const { p: foot, corner = null, median, lum } = c.spot; s.poles.push({ p: foot, ...(median && { median }), kind: 'mast', corner, arms: [], extras: [], h: 7.4, ...(lum && { lum }) }); }
			const to = c.spot ? s.poles.length - 1 : c.qi, pole = s.poles[to], evp = old.extras.includes('evp');
			old.arms.splice(ai, 1);
			pole.arms.push(arm);
			if (evp && !pole.extras.includes('evp')) pole.extras.push('evp');
			for (const q of s.heads) if (q.mount === 'arm' && q.pole === pi && q.arm > ai) q.arm--;
			mine.forEach((q, i) => Object.assign(s.heads[sig.heads.indexOf(q)], { pole: to, arm: pole.arms.length - 1, u: c.us[i] }));
			if (!clear(s, pole, arm, !!c.spot)) continue;
			leave(s, pi, to);
			clearSights(s, () => check(s, pack));
			const after = count(check(s, pack));
			if (Object.entries(after).some(([k, n]) => n > (before[k] || 0)) || blocked(s)[0] > seen) continue;
			return { sig: s, was: a.len, len: arm.len, bare: round(bare), bound: ap.bound, phase: ap.phase, how: c.spot ? (c.spot.median ? 'a mast in the median' : 'a pole at the far left corner') : `the pole of phase ${pole.arms[0].phase}`, side: c.d > 0 ? 'right' : 'left' };
		}
	}
	return null;
}

/** Hangs what it can shorter, in the signal itself. What was changed. */
export function shorten(sig, opts) {
	const out = [];
	for (let k = 0; k < 8; k++) {
		const q = shorter(sig, opts);
		if (!q) break;
		for (const l of ['poles', 'heads', 'peds', 'bikes']) if (sig[l]) sig[l].splice(0, sig[l].length, ...q.sig[l]);
		sig.was = q.sig.was; sig.had = q.sig.had;
		out.push({ was: q.was, len: q.len, bare: q.bare, bound: q.bound, how: q.how, side: q.side });
	}
	// More poles may be added later, for buttons of their own: those that came after the others still do.
	if (out.length && sig.poles.length !== sig.had) for (let k = 0; k < 8; k++) sig.was[sig.had + k] = sig.poles.length + k;
	return out;
}

/** What is wrong with the arms of a signal: one that another pole of the same signal would hold much shorter. A house rule. */
export const long = (sig, opts) => { const q = shorter(sig, opts); return q ? [{ level: 'must', rule: 'long arm', text: `${sig.name}, ${q.bound}: an arm of ${q.was.toFixed(1)} m, ${q.bare.toFixed(1)} m of it bare, where ${q.len.toFixed(1)} m would do from ${q.how}` }] : []; };

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
	let bad = 0;
	for (const dir of process.argv.slice(2)) {
		const world = JSON.parse(fs.readFileSync(path.join(dir, 'world.json'))), { default: MAP } = await import(`./maps/${path.basename(dir)}.mjs`);
		const found = world.signals.filter((s) => !s.hybrid).flatMap((s) => long(s, { pack: MAP.pack ? packOf(MAP.pack) : packOf() }));
		for (const f of found) console.log(`   ${f.text}`);
		console.log(`${path.basename(dir)}: ${world.signals.reduce((n, s) => n + s.poles.reduce((k, p) => k + p.arms.length, 0), 0)} mast arms, ${found.length} signals with one that is longer than it has to be`);
		bad += found.length;
	}
	process.exit(bad ? 1 : 0);
}
