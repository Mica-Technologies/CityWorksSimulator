// Checks every designed signal against the MUTCD, 11th Edition, Part 4, and what the map's rule pack adds (rules.mjs).
// `must` is a Standard; `should` is Guidance. The build prints what fails; nothing marked `must` may.
// Some Guidance is held as a `must` here all the same, so that the build never gets looser: those say so.
// Rules that begin with MA are the state's own and have not been read in its text: they are marked so.
import { packOf, checkSignal } from './rules.mjs';

const FT = 0.3048;
/** Added to what fails a rule that is Guidance in the manual and a house rule here. */
export const HOUSE = ' (Guidance in the 11th Edition, held as a must here)';
/** Middle of a pedestrian head above the sidewalk and half its height, as the game hangs it (site_view.gd). */
const PED = [2.72, 0.24];
/** Seconds a driver needs: one to react, then 10 ft/s2 to stop; and to clear the width with a 20 ft car. */
export const kinematic = (mph, widthFt) => { const v = mph * 1.46667; return [1 + v / 20, (widthFt + 20) / v - 1]; };

/** From the middle of a cluster to the fronts of its heads, and that much more beside one with five sections. The game draws it so: HeadMounts.around. */
export const CLUSTER = 0.36, WIDER = 0.17;

/** Where a head really hangs: [x, z], and the height of its middle above the road. */
export function headAt(sig, h) {
	if (h.mount === 'span') {
		const s = sig.spans[h.span], a = sig.poles[s.a].p, b = sig.poles[s.b].p, L = Math.hypot(b[0] - a[0], b[2] - a[2]);
		// Those that share a hanger stand round it, each toward its own drivers.
		const by = sig.heads.filter((q) => q !== h && q.mount === 'span' && q.span === h.span && Math.abs(q.u - h.u) < 0.05), out = by.length ? CLUSTER + (by.some((q) => q.type === 'doghouse') ? WIDER : 0) : 0;
		return [a[0] + (b[0] - a[0]) * h.u / L - h.h[0] * out, a[2] + (b[2] - a[2]) * h.u / L - h.h[1] * out, 6.0];
	}
	const p = sig.poles[h.pole].p;
	if (h.mount === 'post') return [p[0], p[2], h.y];
	const arm = sig.poles[h.pole].arms[h.arm];
	return [p[0] + arm.dir[0] * h.u, p[2] + arm.dir[1] * h.u, arm.y];
}

/** Height and width of a face with its backplate, metres. */
export const SIZE = { ball3: [1.32, 0.61], arrow3: [1.32, 0.61], fyaL: [1.32, 0.61], fyaR: [1.32, 0.61], fya4: [1.66, 0.61], doghouse: [1.32, 0.97] };
const CIRCULAR = new Set(['ball3', 'doghouse']);

/** Where a post stands from the end of the crosswalk that a head on it faces across: behind the kerb, and to the side. */
export const buttonAt = (p, c, q) => {
	const [e] = q.face[0] * (c.b[0] - c.a[0]) + q.face[1] * (c.b[2] - c.a[2]) > 0 ? [c.a] : [c.b], x = p[0] - e[0], z = p[2] - e[2];
	return [-(x * q.face[0] + z * q.face[1]), Math.abs(x * q.face[1] - z * q.face[0])];
};
export const buttonOk = (s, o, c) => s > 0.45 && s < 3.06 && o < c.w / 2 + 1.53;

/** A walk that begins before the green beside it (4I.06): how long, who may turn across it, and who can hear of it. */
export function checkLead(sig, legs) {
	const out = [], say = (level, rule, text) => out.push({ level, rule, text: `${sig.name}: ${text}` });
	for (const [k, p] of Object.entries(sig.phases)) {
		if (!p.lead) continue;
		if (p.lead < 3) say('must', '4I.06', `the walk on ${k} comes only ${p.lead} s early${HOUSE}`);
		if (p.walk && p.lead > p.walk) say('must', '4I.06', `the walk on ${k} is over before the green${HOUSE}`);
		const pair = sig.phases[{ 2: 6, 6: 2, 4: 8, 8: 4 }[k]];
		if (pair && pair.lead !== p.lead) say('must', '4I.06', `the cars across from ${k} may turn left into the early walk${HOUSE}`);
	}
	for (const ap of sig.approaches) {
		const over = sig.crosswalks.some((c) => c.leg === legs[ap.leg].moves.R && c.phase === ap.phase);
		if (sig.phases[ap.phase].lead && over && ap.moves.includes('R') && !ap.ntor) say('must', '2B.60', `${ap.bound}: right on red into the early walk${HOUSE}`);
	}
	if (sig.peds.some((q) => !q.button && sig.phases[q.phase].lead)) say('must', '4I.06', `an early walk, and no button that speaks${HOUSE}`);
	return out;
}

export function check(sig, pack = packOf()) {
	const out = [], seen = new Map();
	const say = (level, rule, ap, text) => out.push({ level, rule, text: `${sig.name}, ${ap.bound}: ${text}` });
	for (const ap of sig.approaches) {
		const h = ap.heading, r = [-h[1], h[0]], S = [ap.stop[0], ap.stop[2]];
		const os = ap.lanes.map((l) => l.o), mid = (Math.min(...os) + Math.max(...os)) / 2;
		const f = sig.heads.filter((q) => q.leg === ap.leg).map((q) => {
			const [x, z, y] = headAt(sig, q), dx = x - S[0], dz = z - S[1];
			return { ...q, along: (dx * h[0] + dz * h[1]) / FT, o: dx * r[0] + dz * r[1], cy: y };
		});
		seen.set(ap, f.map((q) => ({ type: q.type, mount: q.mount, cy: q.cy, half: SIZE[q.type][0] / 2 })));
		const fast = ap.mph + pack.over(ap.mph) >= 45;
		const has = (m) => ap.lanes.some((l) => l.mv.includes(m));
		const thruLanes = ap.lanes.filter((l) => l.mv.includes('T'));
		const main = f.filter((q) => (ap.thru ? CIRCULAR.has(q.type) : true) && !q.extra);
		// 4D.05: two primary faces for the through (or major turning) movement.
		if (main.length < 2) say('must', '4D.05', ap, `${main.length} primary faces`);
		// Table 4D-1.
		const n = thruLanes.length;
		if (fast && ap.thru) {
			if (main.length < Math.max(2, n)) say('should', 'T4D-1', ap, `${main.length} faces for ${n} through lanes`);
			if (main.filter((q) => q.mount !== 'post').length < (n >= 4 ? 3 : n >= 3 ? 2 : 1)) say('should', 'T4D-1', ap, 'too few overhead');
		}
		// 4D.07: one face within 20 degrees of the approach, seen from 10 ft behind the stop line,
		// and the same one 40 to 180 ft beyond it.
		const near = f.some((q) => q.along < 30);          // then farther than 180 ft is allowed
		const good = main.filter((q) => q.along >= 40 && (q.along <= 180 || near) && Math.abs(q.o - mid) / FT <= (q.along + 10) * Math.tan(20 * Math.PI / 180));
		if (!good.length) say('must', '4D.07/08', ap, `no face in the cone: ${main.map((q) => `${q.along.toFixed(0)} ft on, ${((q.o - mid) / FT).toFixed(0)} ft over`).join('; ')}`);
		else if (good.length < 2) say('should', '4D.07', ap, 'only one face in the cone');
		// Massachusetts: overhead faces for three lanes or two through lanes (4D.05, 06A), and no through face
		// left of the left-turn face on the same support (4D.07, 13A).
		if (pack.rules['MA 4D.05 (unverified)'] && (ap.lanes.length >= 3 || n >= 2) && !f.some((q) => q.mount !== 'post')) say('should', 'MA 4D.05 (unverified)', ap, 'no overhead faces');
		if (pack.rules['MA 4D.07 (unverified)']) for (const q of f) if (q.phase === ap.leftPhase && q.phase > 0 && !CIRCULAR.has(q.type) && q.mount !== 'post') for (const t of f) if (CIRCULAR.has(t.type) && t.mount === q.mount && t.pole === q.pole && t.arm === q.arm && t.span === q.span && t.o < q.o - 0.1) say('must', 'MA 4D.07 (unverified)', ap, 'through face left of the left-turn face');
		// 8 ft between faces; a cluster is measured from its nearest column.
		const s = [...f].filter((q) => !q.extra).sort((a, b) => a.o - b.o);
		for (let i = 1; i < s.length; i++) {
			const gap = (s[i].o - s[i - 1].o - (s[i - 1].type === 'doghouse' ? 0.18 : 0) - (s[i].type === 'doghouse' ? 0.18 : 0)) / FT;
			// A Standard between two faces for the through movement, and between two of one turn's own faces
			// with one of them over the road; Guidance between the faces of two movements.
			const both = CIRCULAR.has(s[i].type) && CIRCULAR.has(s[i - 1].type), turn = !CIRCULAR.has(s[i].type) && s[i].type === s[i - 1].type && s[i].phase === s[i - 1].phase && (s[i].mount !== 'post' || s[i - 1].mount !== 'post');
			if (gap < 7.995) say(both || turn ? 'must' : 'should', '4D.07', ap, `faces ${gap.toFixed(1)} ft apart (${s[i - 1].type}, ${s[i].type})`);
		}
		const posts = main.filter((q) => q.mount === 'post');
		if (main.length && main.length === posts.length && !(posts.some((q) => q.o > Math.max(...os)) && posts.some((q) => q.o < Math.min(...os)))) say('must', '4D.07', ap, 'post faces not one each side');
		for (const q of f) {
			const half = SIZE[q.type][0] / 2;
			if (q.mount !== 'post' && (q.cy - half) / FT < 15) say('must', '4D.09', ap, `${q.type} ${((q.cy - half) / FT).toFixed(1)} ft over the road`);
			if (q.mount === 'post' && (q.cy - 0.52) / FT < 8) say('must', '4D.09', ap, 'post face under 8 ft');
			if (q.mount === 'post' && (q.cy - 0.52) / FT > 19) say('must', '4D.09', ap, `bottom of a post face over 19 ft${HOUSE}`);
			const top = (q.cy + half) / FT, lim = q.along >= 53 ? 25.6 : 21 + (q.along - 40) * 4.6 / 13;
			if (q.mount !== 'post' && q.along >= 40 && top > lim + 0.05) say('should', '4D.09', ap, `top at ${top.toFixed(1)} ft, ${q.along.toFixed(0)} ft away`);
			if (q.along > 180 && !near) say('must', '4D.08', ap, `face ${q.along.toFixed(0)} ft away and none on the near side`);
			// Separate turn faces only over their own lane; none without a mandatory lane.
			if (['arrow3', 'fya4', 'fyaL'].includes(q.type)) {
				const lanes = ap.lanes.filter((l) => l.mv === 'L');
				if (!lanes.length) say('must', '4F.04', ap, 'separate left face without a left lane');
				else if (q.mount !== 'post' && !lanes.some((l) => Math.abs(l.o - q.o) < 1.7)) say('should', '4D.07', ap, 'left face not over its lane');
			}
			if (q.type === 'ball3' && q.mount !== 'post' && ap.thru && ap.lanes.some((l) => l.mv === 'L' && Math.abs(l.o - q.o) < 1.55)) say('should', '4D.07', ap, 'circular green over the left-turn lane');
			if (q.type === 'ball3' && ap.thru && q.mount !== 'post' && ap.lanes.some((l) => l.mv === 'R' && Math.abs(l.o - q.o) < 1.2)) say('should', 'right-turn lane (unverified)', ap, 'circular face centred on the right-turn lane');
		}
		// 4F.16: no circular green to a stem posted 35 or more.
		if (!ap.thru && ap.mph >= 35 && f.some((q) => CIRCULAR.has(q.type))) say('must', '4F.16', ap, `circular green on a ${ap.mph} mph stem`);
		if (['protected', 'fya'].includes(ap.left) && ap.lanes.filter((l) => l.mv === 'L').length > f.filter((q) => ['arrow3', 'fya4'].includes(q.type)).length) say('should', '4D.05', ap, 'a left lane without its face');
		void has;
	}
	// Chapter 4H, Massachusetts 4H.01 and Part 9: bicycle faces, boxes and separated lanes.
	const ride = (level, rule, text) => out.push({ level, rule, text: `${sig.name}: ${text}` }), legs = sig.legs || [];
	for (const b of sig.bikes || []) {
		const q = sig.poles[b.pole], low = (b.y - (b.size === 20 ? 0.4 : 0.22)) / FT, main = b.size !== 10;
		if (legs[b.leg] && !['path', 'protected'].includes(legs[b.leg].e.bike?.kind)) ride('must', '4H.02', 'bicycle face for a lane shared with cars');
		if (main && b.sign === '') ride('must', '4H.03', 'bicycle face without its sign');
		if (main && b.dist / FT > 120 && !sig.bikes.some((o) => o.leg === b.leg && o.size === 10)) ride('must', '4H.08', `bicycle face ${b.dist} m away and none on the near side`);
		else if (main && b.dist / FT > 80 && !sig.bikes.some((o) => o.leg === b.leg && o.size === 10)) ride('should', '4H.08', 'bicycle face far away and none on the near side');
		if (!main && !sig.bikes.some((o) => o.leg === b.leg && o.size !== 10)) ride('must', '4H.07', 'only a small bicycle face');
		if (main ? low < 7 : low < 4 || low > 8) ride('must', '4H.09', `bicycle face ${low.toFixed(1)} ft up`);
		for (const c of sig.heads) { const [x, z] = headAt(sig, c), [cx, cz, cy] = [q.p[0], q.p[2], headAt(sig, c)[2]]; if (Math.hypot(x - cx, z - cz, cy - b.y) < 0.9) ride('should', '4H.08', 'bicycle face within 3 ft of a car face'); }
	}
	if (sig.bike) {
		const p = sig.bike.parents, w = sig.bike.water;
		if (!p.every((k) => sig.phases[k])) ride('must', '4H.01', 'bicycle overlap of a phase that is not there');
		// No street may leave across the path while it is green, and nobody may be walking over it.
		if (legs.some((l) => l.e.bike?.kind !== 'path' && l.d[0] * w[0] + l.d[1] * w[1] > 0.35)) ride('must', '4H.01', 'turning cars cross the bicycle green');
		if (pack.rules['MA 4H.01 (unverified)'] && sig.bike.walks.some((k) => p.includes(k))) ride('must', 'MA 4H.01 (unverified)', 'people walk across the bicycle green');
		const y = Math.max(...p.map((k) => sig.phases[k].yellow)), r = Math.max(...p.map((k) => sig.phases[k].red));
		if (y < 3) ride('must', '4H.11', `bicycle yellow ${y}${HOUSE}`);
		if (sig.bike.min + y + r < 6 + (sig.bike.width + 1.83) / 4.47 - 0.01) ride('should', '4H.11', 'bicycle minimum too short');
	}
	for (const ap of sig.approaches) {
		const l = legs[ap.leg], e = l?.e, end = e?.ends[l.end];
		if (!e?.bike) continue;
		if (['lane', 'buffered', 'protected'].includes(e.bike.kind) && end.lanes.some((q) => q.rightLane)) say('must', '9E.02', ap, 'bicycle lane to the right of a right-turn lane');
		if (e.bike.kind === 'shared' && (ap.mph >= 40 || e.sec.w / 2 + e.sec.os < 3.65)) say('must', '9E.09', ap, `shared lane mark too near the kerb, or on a fast street${HOUSE}`);
		if (end.box && !ap.ntor) say('must', '9E.12', ap, 'bicycle box where cars may turn on red');
		if (end.box && end.stop - end.xw[1] - 0.6 < 3.05) say('must', '9E.12', ap, 'bicycle box less than 10 ft deep');
		if (e.bike.kind === 'protected') for (const o of sig.approaches) if (!o.ntor) say('must', '9E.07', o, 'turn on red across a separated lane');
		if (sig.phases[ap.phase].bikeMin === undefined && e.bike.kind !== 'shared') say('should', '4H.11', ap, 'no bicycle minimum green');
	}
	for (const s of sig.stages || []) {
		if (sig.phases[s.phase].recall === 'none') ride('must', '9E.11', 'two-stage box on a phase that has to be called');
		if (!sig.approaches.find((a) => a.phase === s.phase && a.leg === s.leg)?.ntor) ride('must', '9E.11', 'two-stage box where cars may turn on red');
	}
	// 4I.03: pedestrian heads 7 to 10 ft up. 4I.06: the change interval and what follows it cover the crossing
	// at the speed it was worked out for, with 2 s of buffer (Standards). 3.5 ft/s and 7 s of walk are Guidance
	// and house rules; 3 ft/s for the whole crossing from the button, 6 ft back, is Guidance.
	const one = (level, rule, text) => out.push({ level, rule, text: `${sig.name}: ${text}` });
	for (const c of sig.crosswalks) {
		const p = sig.phases[c.phase], ft = c.len / FT, end = p.fdw + p.yellow + p.red;
		if (p.yellow + p.red < 2) one('must', '4I.06', `no 2 s buffer after the walk on ${c.phase}`);
		if (end < ft / 3.5) one('must', '4I.06', `${end.toFixed(1)} s to clear ${ft.toFixed(0)} ft on ${c.phase}, over 3.5 ft/s${HOUSE}`);
		if (p.walk < 7) one('must', '4I.06', `walk ${p.walk} s on ${c.phase}${HOUSE}`);
		if (p.walk + end < (ft + 6) / 3) one('should', '4I.06', `walk and clearance ${(p.walk + end).toFixed(1)} s for ${ft.toFixed(0)} ft on ${c.phase}`);
		const mine = sig.peds.filter((q) => q.leg === c.leg);
		if (mine.length !== 2) one('must', '4I (unverified)', 'crosswalk without two heads');
		for (const q of mine) { const low = ((q.y ?? PED[0]) - PED[1]) / FT; if (low < 7 || low > 10) one('must', '4I.03', `pedestrian head ${low.toFixed(1)} ft up`); }
		// 4I.05: the button within 5 ft of the outside of the crosswalk and 1.5 to 10 ft from the kerb.
		for (const q of mine) if (q.button) { const [s, o] = buttonAt(sig.poles[q.pole].p, c, q); if (!buttonOk(s, o, c)) one('should', '4I.05', `button ${(o / FT).toFixed(0)} ft from the middle of the crosswalk and ${(s / FT).toFixed(0)} ft from the curb`); }
	}
	// 4I.05: two buttons at a corner 10 ft apart, so that nobody takes one for the other, which those with a tone need
	// all the more (4K.02). Where one stands has to show whose it is: beside its crosswalk, with room to face it from there.
	const buttons = sig.peds.filter((q) => q.button);
	buttons.forEach((q, i) => {
		const c = sig.crosswalks.find((c) => c.leg === q.leg), p = sig.poles[q.pole].p;
		if (c && buttonAt(p, c, q)[1] < 0.25) one('must', '4I.05', `the button for ${q.phase} stands in line with its crosswalk, and neither side of it shows whose it is`);
		for (const r of buttons.slice(i + 1)) { const g = Math.hypot(p[0] - sig.poles[r.pole].p[0], p[2] - sig.poles[r.pole].p[2]) / FT; if (g < 10) one('should', '4I.05', `buttons for ${q.phase} and ${r.phase} ${g.toFixed(1)} ft apart`); }
	});
	// 4A.07: posts stand outside the lines of the crosswalk, not in the way of those who use it.
	for (const c of sig.crosswalks) for (const [e, o] of [[c.a, c.b], [c.b, c.a]]) for (const q of sig.poles) {
		const L = Math.hypot(e[0] - o[0], e[2] - o[2]), f = [(e[0] - o[0]) / L, (e[2] - o[2]) / L], x = q.p[0] - e[0], z = q.p[2] - e[2];
		if (Math.abs(x * f[0] + z * f[1]) < 3 && Math.abs(x * f[1] - z * f[0]) < c.w / 2) one('should', '4A.07', `${q.kind} in the path of a crosswalk`);
	}
	// 4F.17: how long yellow and red last must come from engineering practice: here the kinematic equation.
	// The 3 to 6 s range of yellow and the 6 s limit of red are Guidance, and house rules.
	for (const [k, p] of Object.entries(sig.phases)) {
		const [y, r] = kinematic(p.v85, p.width || 0);
		if (!(p.yellow > 0) || p.yellow < y - 0.05) one('must', '4F.17', `yellow ${p.yellow} s on ${k}, ${y.toFixed(1)} s needed at ${p.v85} mph`);
		if (p.width && !(p.red >= Math.min(r, 6) - 0.05)) one('must', '4F.17', `red ${p.red} s on ${k}, ${r.toFixed(1)} s needed for ${p.width} ft`);
		if (p.yellow < 3 || p.yellow > 6 || p.red > 6) one('must', '4F.17', `clearance ${p.yellow}/${p.red} on ${k}${HOUSE}`);
	}
	// 3B.19 and 3C.03: the stop line 4 ft before the crosswalk, or 4 to 30 ft from the street it stops for.
	for (const ap of sig.approaches) {
		const l = legs[ap.leg], end = l?.e.ends[l.end];
		if (!end) continue;
		const to = (end.stop - (end.xw ? end.xw[1] : l.cut)) / FT;
		if (!(end.stop > 0)) say('should', '3B.19', ap, 'no stop line');
		else if (to < 3.999 || (!end.xw && to > 30)) say('should', '3B.19', ap, `stop line ${to.toFixed(2)} ft before the ${end.xw ? 'crosswalk' : 'street'}`);
		if (end.xw && (end.xw[1] - end.xw[0]) / FT < 6) say('must', '3C.03', ap, 'crosswalk under 6 ft wide');
	}
	return [...out, ...checkSignal(sig, pack, seen)];
}
