// Runs the MUTCD checks on one good intersection and one good street, then breaks each rule on purpose:
//   node tools/world/mutcd_test.mjs
// A broken Standard has to come back as `must`, broken Guidance as `should`, and the good ones as nothing.
// `house` is Guidance that stops the build all the same, and says that it is.
import { check, kinematic, HOUSE } from './mutcd.mjs';
import * as signs from './signs.mjs';
import * as parking from './parking.mjs';
import { width, centre } from './network.mjs';
import { Path } from './util.mjs';

let bad = 0, n = 0;
const FT = 0.3048;
const expect = (what, found, level, rule) => {
	n++;
	const ok = level === 'house' ? found.some((f) => f.level === 'must' && f.rule === rule && f.text.endsWith(HOUSE)) : rule ? found.some((f) => f.level === level && f.rule === rule && !f.text.endsWith(HOUSE)) && (level === 'must' || !found.some((f) => f.level === 'must')) : !found.length;
	if (!ok) { bad++; console.log(`FAIL  ${what}: ${found.map((f) => `${f.level} ${f.rule} ${f.text}`).join(' | ') || 'nothing found'}`); }
};

/** A two-lane street northbound at a signal: two faces on an arm 60 ft on, a crosswalk, its two walkers' heads. */
const signal = () => {
	const [y, r] = kinematic(37, 80), up = (v) => Math.ceil(v * 10) / 10;
	const end = { stop: 11.3, xw: [7, 10], lanes: [{ mv: 'TR' }] };
	return {
		name: 'Test Street at Trial Avenue', bikes: [], stages: [], spans: [],
		legs: [{ d: [0, 1], cut: 6.3, end: 0, e: { ends: [end], sec: { n: 1 } } }],
		approaches: [{ leg: 0, bound: 'northbound', heading: [0, -1], stop: [0, 0, 11.3], mph: 30, thru: true, left: 'none', leftPhase: 0, phase: 2, ntor: false, lanes: [{ o: 1.7, mv: 'LTR' }] }],
		poles: [
			{ kind: 'mast', p: [7, 0, -7], arms: [{ dir: [-1, 0], y: 6 }] },
			{ kind: 'pedestal', p: [6.6, 0, 10.6], arms: [] }, { kind: 'pedestal', p: [-6.6, 0, 10.6], arms: [] },
			{ kind: 'post', p: [-6.5, 0, -7], arms: [] }, { kind: 'post', p: [6.5, 0, -7], arms: [] },
		],
		heads: [0.4, 3.0].map((o) => ({ leg: 0, type: 'ball3', phase: 2, mount: 'arm', pole: 0, arm: 0, u: 7 - o })),
		crosswalks: [{ leg: 0, phase: 4, a: [5, 0, 8.5], b: [-5, 0, 8.5], w: 3, len: 10 }],
		peds: [{ leg: 0, phase: 4, pole: 1, face: [-1, 0], button: true }, { leg: 0, phase: 4, pole: 2, face: [1, 0], button: true }],
		phases: { 2: { mph: 30, v85: 37, width: 80, yellow: up(y), red: up(Math.max(1, r)) }, 4: { v85: 37, width: 80, yellow: up(y), red: up(Math.max(1, r)), walk: 7, fdw: 10 } },
	};
};
const on = (what, level, rule, change) => { const s = signal(); change(s); expect(what, check(s), level, rule); };
const post = (s, ...poles) => { s.heads = poles.map((pole) => ({ leg: 0, type: 'ball3', phase: 2, mount: 'post', pole, y: 3.6 })); };
expect('a good signal', check(signal()));
on('one primary face', 'must', '4D.05', (s) => s.heads.pop());
on('both faces out of the cone', 'must', '4D.07/08', (s) => { s.poles[0].p[0] = 24; s.heads.forEach((h) => { h.u -= 2; }); });
on('both faces too near', 'must', '4D.07/08', (s) => { s.poles[0].p[2] = 1; });
on('faces 5 ft apart', 'must', '4D.07', (s) => { s.heads[1].u = s.heads[0].u - 5 * FT; });
on('both posts on one side', 'must', '4D.07', (s) => { post(s, 0, 4); s.poles[0].p[0] = 9.5; });
on('the same on the stem of a T', 'must', '4D.07', (s) => { post(s, 0, 4); s.poles[0].p[0] = 9.5; s.approaches[0].thru = false; });
on('an arm 14 ft up', 'must', '4D.09', (s) => { s.poles[0].arms[0].y = 14 * FT + 0.66; });
on('an arm too high for its distance', 'should', '4D.09', (s) => { s.poles[0].arms[0].y = 7.6; });
on('a post face 7 ft up', 'must', '4D.09', (s) => { post(s, 3, 4); s.heads[0].y = 7 * FT + 0.52; });
on('a post face 20 ft up', 'house', '4D.09', (s) => { post(s, 3, 4); s.heads[0].y = 20 * FT + 0.52; });
on('a left face without a left lane', 'must', '4F.04', (s) => s.heads.push({ leg: 0, type: 'arrow3', phase: 5, mount: 'arm', pole: 0, arm: 0, u: 10 }));
on('a green ball on a fast stem', 'must', '4F.16', (s) => { s.approaches[0].thru = false; s.approaches[0].mph = 35; });
on('yellow short of the equation', 'must', '4F.17', (s) => { s.phases[2].yellow = 3.2; });
on('no red clearance', 'must', '4F.17', (s) => { s.phases[2].width = 120; s.phases[2].red = 0; });
on('yellow over 6 s', 'house', '4F.17', (s) => { s.phases[2].yellow = 6.4; });
on('red over 6 s', 'house', '4F.17', (s) => { s.phases[2].red = 6.5; });
on('yellow under 3 s', 'house', '4F.17', (s) => { s.phases[2].v85 = 20; s.phases[2].yellow = 2.6; });
on('a bicycle yellow of 2.5 s', 'house', '4H.11', (s) => { s.phases[2].yellow = 2.5; s.bike = { parents: [2], water: [1, 0], walks: [], min: 9, width: 20 }; });
on('a walk of 5 s', 'house', '4I.06', (s) => { s.phases[4].walk = 5; s.phases[4].fdw = 12; });
on('no buffer after the walk', 'must', '4I.06', (s) => { s.phases[4].yellow = 1; s.phases[4].red = 0.5; s.phases[4].fdw = 20; });
on('no time to clear the crossing', 'house', '4I.06', (s) => { s.phases[4].fdw = 1; });
on('no time from the button', 'should', '4I.06', (s) => { const p = s.phases[4]; s.crosswalks[0].len = 160 * FT; p.fdw = 160 / 3.5 - p.yellow - p.red + 0.1; });
on('a crossing at 3.8 ft/s', 'house', '4I.06', (s) => { s.crosswalks[0].len = 3.8 * FT * (10 + s.phases[4].yellow + s.phases[4].red); });
on('a pedestrian head 6 ft up', 'must', '4I.03', (s) => { s.peds[0].y = 6 * FT + 0.24; });
on('a button out of reach', 'should', '4I.05', (s) => { s.poles[1].p[2] = 13; });
on('a pole in front of the ramp', 'should', '4A.07', (s) => { s.poles[1].p[2] = 8.5; });
on('a stop line 2 ft from the crosswalk', 'should', '3B.19', (s) => { s.legs[0].e.ends[0].stop = 10.6; });
on('a crosswalk 5 ft wide', 'must', '3C.03', (s) => { s.legs[0].e.ends[0].xw = [8.5, 10]; });

/** Two streets of 400 m that meet at an all-way stop, one of them over a railroad, with the plan the builder makes. */
const town = () => {
	const node = (p, ctl) => ({ p, ctl, legs: [] }), nodes = [node([0, 0], 'stop'), node([400, 0], 'gate'), node([0, 400], 'gate'), node([-400, 0], 'gate'), node([0, -400], 'gate')];
	const edges = [1, 2, 3, 4].map((b, id) => {
		const path = new Path([nodes[0].p, nodes[b].p]);
		return { id, a: 0, b, name: id % 2 ? 'Trial Avenue' : 'Test Street', cls: 'minor', path, len: 400, vol: 8000, sec: { n: 1, w: 3.4, c: 0, os: 1.5, verge: 1.2, walk: 1.6, mph: 35 }, ends: [{ cut: 6, stop: 7.25, lanes: [{}] }, { cut: 0, stop: 0, lanes: [] }] };
	});
	for (const e of edges) for (const end of [0, 1]) {
		const n = nodes[end ? e.b : e.a], d = e.path.dir(0).map((v) => v * (end ? -1 : 1));
		n.legs.push({ e, end, d, cut: e.ends[end].cut, in: true, out: true, stops: n.ctl === 'stop' });
	}
	const net = { nodes, edges }, crossings = [{ e: edges[0], s: 200 }];
	edges[0].rail = crossings[0];
	const taken = [];
	const plan = signs.plan({ net, crossings, roadY: () => 0, isBridge: () => false, KERB: 0.15, taken: (p, r) => taken.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < r), keep: (p) => taken.push(p) });
	return { net, crossings, signs: plan, line: { ...signs.LINE }, words: [{ where: 'Test Street', text: ['BUS', 'ONLY'], at: [0, 12] }], busLanes: [{ e: edges[0], sign: true, word: true, last: true, ends: true }], unmarked: [] };
};
const street = (what, level, rule, change) => { const t = town(); change(t); expect(what, signs.check(t), level, rule); };
const drop = (t, code) => { t.signs.splice(t.signs.findIndex((q) => q.code === code), 1); };
expect('good streets', signs.check(town()));
street('a corner without its STOP sign', 'must', '2B.18', (t) => drop(t, 'R1-1'));
street('an all-way stop that does not say so', 'must', '2B.04', (t) => drop(t, 'R1-3P'));
street('a STOP sign on the left', 'must', '2B.18', (t) => { t.signs[0].side *= -1; });
street('a small STOP sign before two lanes', 'must', '2B.03', (t) => { t.signs[0].leg.e.ends[0].lanes.push({}); });
street('a sign 6 ft up', 'must', '2A.15', (t) => { t.signs[0].up -= 0.3; });
street('a sign over the curb', 'should', '2A.16', (t) => { t.signs[0].off = 0.45; });
street('a rural sign 8 ft from the lane', 'should', '2A.16', (t) => { t.net.edges[1].rural = true; });
street('a limit that changes unannounced', 'must', '2B.21', (t) => { t.net.edges[2].sec.mph = 30; for (const q of t.signs) if (q.e === t.net.edges[2]) q.text = '30'; });
street('a limit of 33', 'must', '2B.21', (t) => { for (const e of t.net.edges) e.sec.mph = 33; for (const q of t.signs) if (q.text) q.text = '33'; });
street('no warning of the track', 'must', '8B.06', (t) => { t.crossings[0].signs.pop(); });
street('a warning 30 m from the track', 'must', '8B.06', (t) => { const q = t.crossings[0].signs[0]; q.s = 200 - 30 * q.side; });
street('no X on the pavement', 'must', '8C.02', (t) => { t.crossings[0].marks.pop(); });
street('an X away from its sign', 'should', '8C.02', (t) => { t.crossings[0].marks[0].s += 15; });
street('lines 3 in wide', 'must', '3A.04', (t) => { t.line.normal = 0.076; t.line.wide = 0.2; });
street('wide lines that are not', 'must', '3A.04', (t) => { t.line.wide = 0.2; });
street('stop lines 8 in wide', 'should', '3B.19', (t) => { t.line.stop = 0.2; });
street('ONLY before BUS', 'should', '3B.21', (t) => { t.words[0].at = [5, 0]; });
street('words too close', 'should', '3B.20', (t) => { t.words[0].at = [0, 5]; });
street('a busy street without a center line', 'must', '3B.02', (t) => { t.unmarked.push(t.net.edges[0]); });
street('a bus lane without its sign', 'must', '2G.03', (t) => { t.busLanes[0].sign = false; });
street('a bus lane without its words', 'must', '3E.03', (t) => { t.busLanes[0].word = false; });
street('a bus lane that just stops', 'must', '2G.07', (t) => { t.busLanes[0].ends = false; });
// ---------------------------------------------------------------- parking
/** Two blocks downtown with a hydrant and a bus stop, laid out as the build does it, and one without room to park. */
const curbs = () => {
	const E = (id, name, cls, strip, os) => ({ id, name, cls, district: 'downtown', a: 0, b: 1, len: 220, path: new Path([[0, id * 100], [220, id * 100]]), sec: { n: 1, w: 3.3, c: 0, os, strip, verge: 0, walk: 3.2, mph: 25 }, ends: [0, 1].map(() => ({ cut: 7, xw: [8, 11], stop: 12.3, L: 0, T: 0, lanes: [{}] })) });
	const edges = [E(0, 'Test Street', 'core', 'park', 2.4), E(1, 'Trial Street', 'main', 'park', 2.4), E(2, 'Proof Street', 'minor', 'bike', 1.5), ...[3, 4, 5, 6].map((i) => E(i, 'Sample Street', 'core', 'park', 2.4))], taken = [];
	const net = { edges, nodes: [{ ctl: 'signal' }, { ctl: 'signal' }] };
	const P = parking.plan({ net, width, centre, isBridge: () => false, roadY: () => 0, KERB: 0.15, transit: { stops: [{ e: 0, dir: 0, zone: [40, 67] }] }, water: { pipes: [{ e: 0 }, { e: 1 }], hydrants: [[100, 0, 6.5, 0, -1, 0, 0, 0, 0, 100], [110, 0, 106.5, 0, -1, 1, 0, 0, 0, 110]] }, taken: (p, r = 0.6) => taken.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < r), keep: (p) => taken.push(p) });
	parking.draw(P, parking.font());
	return P;
};
const zoneOf = (P, kind, long = false) => P.blocks.flatMap((b) => b.zones).find((z) => z.kinds.includes(kind) && (!long || z.b - z.a > 16));
const hung = (z, kind) => z.posts.flatMap((q) => q.hung).filter((k) => k.face.kind === kind);
/** A change to the face of one sign alone, not to all that look like it. */
const repaint = (k, change) => { k.face = { ...k.face, lines: k.face.lines.map((l) => [...l]) }; change(k.face); return k.face; };
const curb = (what, level, rule, change) => { const P = curbs(); change(P); expect(what, parking.check(P), level, rule); };
{ const P = curbs(), have = new Set(P.blocks.flatMap((b) => b.zones.flatMap((z) => z.kinds))); expect('good curbs', parking.check(P)); for (const k of ['none', 'corner', 'load', 'bus', 'clean', 'meter', 'access']) { n++; if (!have.has(k)) { bad++; console.log(`FAIL  the blocks of this test have no ${k} zone`); } } }
curb('a prohibition in green', 'must', '2B.53', (P) => { P.faces.find((f) => f.code === 'R7-1').ink = 'green'; });
curb('a time limit in red', 'must', '2B.53', (P) => { P.faces.find((f) => f.code === 'R7-21').ink = 'red'; });
curb('letters 1.5 in tall', 'should', '2B.53', (P) => { for (const l of P.faces[0].lines) l[1] = 1.5; });
curb('the days above the hours', 'should', '2B.53', (P) => { P.faces.find((f) => f.code === 'R7-2a').lines.reverse(); });
curb('an accessible stall without the symbol', 'must', '2B.53', (P) => { P.faces.find((f) => f.code === 'R7-8').lines.pop(); });
curb('an accessible stall without its sign', 'must', '2B.53', (P) => { zoneOf(P, 'access').posts = []; });
curb('a van stall that does not say so', 'must', '2B.53', (P) => { for (const q of zoneOf(P, 'access').posts) q.hung.pop(); });
curb('street cleaning without its hours', 'must', '2B.53', (P) => { repaint(hung(zoneOf(P, 'clean'), 'clean')[0], (f) => f.lines.splice(2, 1)); });
curb('street cleaning without its day', 'must', '2B.53', (P) => { repaint(hung(zoneOf(P, 'clean'), 'clean')[0], (f) => f.lines.splice(3, 1)); });
curb('a meter sign without the limit', 'must', '2B.53', (P) => { repaint(hung(zoneOf(P, 'meter'), 'meter')[0], (f) => f.lines.shift()); });
curb('a pay station that does not say the limit', 'must', '2B.53', (P) => { repaint(P.blocks.flatMap((b) => b.zones).find((z) => z.pay).pay[0].hung[0], (f) => { f.lines.splice(1, 1); }); });
curb('a pay station sign in words alone', 'must', '2B.53', (P) => { P.faces.find((f) => f.code === 'R7-20').lines.shift(); });
curb('a green sign over a red one', 'should', '2B.53', (P) => { zoneOf(P, 'meter').posts[0].hung.reverse(); });
curb('a parking sign 6 ft up', 'must', '2A.15', (P) => { P.posts[0].hung.at(-1).up -= 0.3; });
curb('a parking sign over the curb', 'should', '2A.16', (P) => { P.posts[0].off = 0.3; });
curb('a parking sign square to the traffic', 'house', '2B.54', (P) => { const q = P.posts[0]; q.f = q.h.map((v) => -v); });
curb('a parking sign turned to traffic from behind', 'house', '2B.54', (P) => { const q = P.posts[0]; q.f = q.f.map((v, i) => v - 2 * q.h[i] * (q.f[0] * q.h[0] + q.f[1] * q.h[1])); });
curb('a bus stop nobody has posted', 'house', '2B.53', (P) => { zoneOf(P, 'bus').posts = []; });
curb('an arrow out of its zone', 'house', '2B.53', (P) => { repaint(hung(zoneOf(P, 'bus'), 'bus')[0], (f) => { f.arrow = 'R'; }); });
curb('a zone that seems to end halfway', 'house', '2B.53', (P) => { const z = P.blocks.flatMap((b) => b.zones).find((v) => v.posts.length > 2 && v.kinds.includes('none')); repaint(z.posts.sort((a, b) => a.d - b.d)[1].hung[0], (f) => { f.arrow = 'R'; }); });
curb('a long zone with nothing in it', 'should', '2B.54', (P) => { const z = P.blocks.flatMap((b) => b.zones).find((v) => v.posts.length > 2 && v.kinds.includes('none')); z.posts = z.posts.filter((q) => q.hung[0].face.arrow !== 'B'); });
curb('a stall at the crosswalk', 'house', '3B.27', (P) => { P.blocks[0].stalls[0].a = 14; });
curb('a stall at the stop line', 'house', '3B.27', (P) => { P.blocks[0].stalls.at(-1).b = 220 - 12.3 - 8; });
curb('a stall at a hydrant', 'house', '3B.18', (P) => { P.blocks[0].hydrants.push((P.blocks[0].stalls[0].a + P.blocks[0].stalls[0].b) / 2); });
curb('a stall of 30 ft', 'should', '3B.27', (P) => { const q = P.blocks[0].stalls[2]; q.a = q.b - 30 * FT; });
curb('stall lines in yellow', 'must', '3B.27', (P) => { P.paint = 'yellow'; });
curb('stall lines 2 in wide', 'should', '3B.27', (P) => { P.line = 0.05; });
console.log(`mutcd ${n} checks, ${bad} failed`);
process.exit(bad ? 1 : 0);
