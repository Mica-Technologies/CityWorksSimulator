// Checks every designed signal against the MUTCD, 11th Edition, Part 4 (and what Massachusetts adds).
// `must` is a Standard; `should` is Guidance. The build prints what fails; nothing marked `must` may.
const FT = 0.3048;

/** Where a head really hangs: [x, z], and the height of its middle above the road. */
export function headAt(sig, h) {
	if (h.mount === 'span') {
		const s = sig.spans[h.span], a = sig.poles[s.a].p, b = sig.poles[s.b].p, L = Math.hypot(b[0] - a[0], b[2] - a[2]);
		return [a[0] + (b[0] - a[0]) * h.u / L, a[2] + (b[2] - a[2]) * h.u / L, 6.0];
	}
	const p = sig.poles[h.pole].p;
	if (h.mount === 'post') return [p[0], p[2], h.y];
	const arm = sig.poles[h.pole].arms[h.arm];
	return [p[0] + arm.dir[0] * h.u, p[2] + arm.dir[1] * h.u, arm.y];
}

/** Height and width of a face with its backplate, metres. */
export const SIZE = { ball3: [1.32, 0.61], arrow3: [1.32, 0.61], fyaL: [1.32, 0.61], fyaR: [1.32, 0.61], fya4: [1.66, 0.61], doghouse: [1.32, 0.97] };
const CIRCULAR = new Set(['ball3', 'doghouse']);

export function check(sig) {
	const out = [];
	const say = (level, rule, ap, text) => out.push({ level, rule, text: `${sig.name}, ${ap.bound}: ${text}` });
	for (const ap of sig.approaches) {
		const h = ap.heading, r = [-h[1], h[0]], S = [ap.stop[0], ap.stop[2]];
		const os = ap.lanes.map((l) => l.o), mid = (Math.min(...os) + Math.max(...os)) / 2;
		const f = sig.heads.filter((q) => q.leg === ap.leg).map((q) => {
			const [x, z, y] = headAt(sig, q), dx = x - S[0], dz = z - S[1];
			return { ...q, along: (dx * h[0] + dz * h[1]) / FT, o: dx * r[0] + dz * r[1], cy: y };
		});
		const fast = ap.mph + 7 >= 45;
		const has = (m) => ap.lanes.some((l) => l.mv.includes(m));
		const thruLanes = ap.lanes.filter((l) => l.mv.includes('T'));
		const main = f.filter((q) => (ap.thru ? CIRCULAR.has(q.type) : true) && !q.extra);
		// 4D.05: two primary faces for the through (or major turning) movement.
		if (main.length < 2 && !(ap.lanes.length === 1 && !ap.thru)) say('must', '4D.05', ap, `${main.length} primary faces`);
		// Table 4D-1.
		const n = thruLanes.length;
		if (fast && ap.thru) {
			if (main.length < Math.max(2, n)) say('should', 'T4D-1', ap, `${main.length} faces for ${n} through lanes`);
			if (main.filter((q) => q.mount !== 'post').length < (n >= 4 ? 3 : n >= 3 ? 2 : 1)) say('should', 'T4D-1', ap, 'too few overhead');
		}
		// 4D.07: one face within 20 degrees of the approach, seen from 10 ft behind the stop line,
		// and the same one 40 to 180 ft beyond it.
		const near = f.some((q) => q.along < 30);          // then farther than 180 ft is allowed
		const good = main.filter((q) => q.along >= 40 && (q.along <= 180 || near) && Math.abs(q.o - mid) / FT <= (q.along + 10) * Math.tan(20.5 * Math.PI / 180));
		if (!good.length) say('must', '4D.07/08', ap, `no face in the cone: ${main.map((q) => `${q.along.toFixed(0)} ft on, ${((q.o - mid) / FT).toFixed(0)} ft over`).join('; ')}`);
		else if (good.length < 2 && ap.lanes.length > 1) say('should', '4D.07', ap, 'only one face in the cone');
		// Massachusetts: overhead faces for three lanes or two through lanes (4D.05, 06A), and no through face
		// left of the left-turn face on the same support (4D.07, 13A).
		if ((ap.lanes.length >= 3 || n >= 2) && !f.some((q) => q.mount !== 'post')) say('should', 'MA 4D.05', ap, 'no overhead faces');
		for (const q of f) if (q.phase === ap.leftPhase && q.phase > 0 && !CIRCULAR.has(q.type) && q.mount !== 'post') for (const t of f) if (CIRCULAR.has(t.type) && t.mount === q.mount && t.pole === q.pole && t.arm === q.arm && t.span === q.span && t.o < q.o - 0.1) say('must', 'MA 4D.07', ap, 'through face left of the left-turn face');
		// 8 ft between faces; a cluster is measured from its nearest column.
		const s = [...f].filter((q) => !q.extra).sort((a, b) => a.o - b.o);
		for (let i = 1; i < s.length; i++) {
			const gap = (s[i].o - s[i - 1].o - (s[i - 1].type === 'doghouse' ? 0.18 : 0) - (s[i].type === 'doghouse' ? 0.18 : 0)) / FT;
			if (gap < 7.95) say(CIRCULAR.has(s[i].type) && CIRCULAR.has(s[i - 1].type) ? 'must' : 'should', '4D.07', ap, `faces ${gap.toFixed(1)} ft apart (${s[i - 1].type}, ${s[i].type})`);
		}
		const posts = main.filter((q) => q.mount === 'post');
		if (ap.thru && main.length === posts.length && !(posts.some((q) => q.o > Math.max(...os)) && posts.some((q) => q.o < Math.min(...os)))) say('must', '4D.07', ap, 'post faces not one each side');
		for (const q of f) {
			const half = SIZE[q.type][0] / 2;
			if (q.mount !== 'post' && (q.cy - half) / FT < 15) say('must', '4D.09', ap, `${q.type} ${((q.cy - half) / FT).toFixed(1)} ft over the road`);
			if (q.mount === 'post' && (q.cy - 0.52) / FT < 8) say('must', '4D.09', ap, 'post face under 8 ft');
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
			if (q.type === 'ball3' && ap.thru && q.mount !== 'post' && ap.lanes.some((l) => l.mv === 'R' && Math.abs(l.o - q.o) < 1.2)) say('should', '4F.11', ap, 'circular face centred on the right-turn lane');
		}
		// 4F.16: no circular green to a stem posted 35 or more.
		if (!ap.thru && ap.mph >= 35 && f.some((q) => CIRCULAR.has(q.type))) say('must', '4F.16', ap, `circular green on a ${ap.mph} mph stem`);
		if (['protected', 'fya'].includes(ap.left) && ap.lanes.filter((l) => l.mv === 'L').length > f.filter((q) => ['arrow3', 'fya4'].includes(q.type)).length) say('should', '4D.05', ap, 'a left lane without its face');
		void has;
	}
	// 4I.03: pedestrian heads 7 to 10 ft up; 4I.06: walk 7 s, and clearance at 3.5 ft/s with a 2 s buffer.
	for (const c of sig.crosswalks) {
		const p = sig.phases[c.phase];
		if (p.walk < 7 || p.fdw + p.yellow + p.red < c.len / FT / 3.5 || p.yellow + p.red < 2) out.push({ level: 'must', rule: '4I.06', text: `${sig.name}: pedestrian timing on ${c.phase}` });
		if (sig.peds.filter((q) => q.leg === c.leg).length !== 2) out.push({ level: 'must', rule: '4I.03', text: `${sig.name}: crosswalk without two heads` });
	}
	// 4I.05: posts stand outside the lines of the crosswalk, not in the way of those who use it.
	for (const c of sig.crosswalks) for (const [e, o] of [[c.a, c.b], [c.b, c.a]]) for (const q of sig.poles) {
		const L = Math.hypot(e[0] - o[0], e[2] - o[2]), f = [(e[0] - o[0]) / L, (e[2] - o[2]) / L], x = q.p[0] - e[0], z = q.p[2] - e[2];
		if (Math.abs(x * f[0] + z * f[1]) < 3 && Math.abs(x * f[1] - z * f[0]) < c.w / 2) out.push({ level: 'should', rule: '4I.05', text: `${sig.name}: ${q.kind} in the path of a crosswalk` });
	}
	for (const p of Object.values(sig.phases)) if (p.yellow < 3 || p.yellow > 6 || p.red > 6) out.push({ level: 'must', rule: '4F.17', text: `${sig.name}: clearance ${p.yellow}/${p.red}` });
	return out;
}
