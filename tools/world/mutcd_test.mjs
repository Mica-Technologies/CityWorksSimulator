// Runs the MUTCD checks on one good intersection and one good street, then breaks each rule on purpose:
//   node tools/world/mutcd_test.mjs
// A broken Standard has to come back as `must`, broken Guidance as `should`, and the good ones as nothing.
// `house` is Guidance that stops the build all the same, and says that it is.
import fs from 'node:fs';
import { check, checkLead, headAt, kinematic, CLUSTER, HOUSE } from './mutcd.mjs';
import { leadFor } from './leads.mjs';
import * as signs from './signs.mjs';
import * as schools from './schools.mjs';
import * as parking from './parking.mjs';
import { width, centre } from './network.mjs';
import { packOf } from './rules.mjs';
import { Path } from './util.mjs';
import { sight, post as pole, slab, round, girth, check as seen } from './sight.mjs';
import * as names from './names.mjs';
import { lettering } from './transit.mjs';
import * as beacons from './beacons.mjs';
import * as midblock from './midblock.mjs';
import * as lights from './stop_lights.mjs';
import { prefabs } from './prefabs.mjs';
import { styleOf } from './styles.mjs';
import * as reach from './arms.mjs';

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
// One wire from corner to corner. The other head on a hanger is for another street, and brings this one nearer to its drivers.
const diagonal = (s, z = 0) => {
	s.poles.push({ kind: 'strain', p: [-12, 0, 12 + z], arms: [] }, { kind: 'strain', p: [12, 0, -12 + z], arms: [] });
	s.spans = [{ a: s.poles.length - 2, b: s.poles.length - 1, y: 7.6 }];
	s.heads = [0.6, 3.1].map((x) => ({ leg: 0, type: 'ball3', phase: 2, mount: 'span', span: 0, u: (x + 12) * Math.SQRT2, h: [0, -1] }));
};
on('faces 5 ft apart on one wire', 'must', '4D.07', (s) => { diagonal(s); s.heads[1].u = s.heads[0].u + 5 * FT * Math.SQRT2; });
on('one wire too near the stop line', 'must', '4D.07/08', (s) => diagonal(s, 6));
{
	const s = signal();
	diagonal(s, -1.8);
	expect('one wire from corner to corner', check(s), undefined, undefined);
	const alone = headAt(s, s.heads[1]);
	s.heads.push({ ...s.heads[1], leg: 1, h: [1, 0] });
	expect('a head toward its own drivers', Math.abs(headAt(s, s.heads[1])[1] - alone[1] - CLUSTER) < 0.001 ? [] : [{ level: 'must', rule: 'cluster', text: 'not where it should be' }]);
}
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
on('two buttons on one pole', 'should', '4I.05', (s) => { s.peds[1].pole = 1; });
on('a button in line with its crosswalk', 'must', '4I.05', (s) => { s.poles[1].p[2] = 8.5; });
on('a pole in front of the ramp', 'should', '4A.07', (s) => { s.poles[1].p[2] = 8.2; });
on('a stop line 2 ft from the crosswalk', 'should', '3B.19', (s) => { s.legs[0].e.ends[0].stop = 10.6; });
on('a crosswalk 5 ft wide', 'must', '3C.03', (s) => { s.legs[0].e.ends[0].xw = [8.5, 10]; });

/** The same signal where people walk over the street to the right, 4 s before the cars that would turn into it. */
const early = (what, rule, change) => {
	const s = signal(), legs = [{ moves: { R: 1 } }, { moves: {} }];
	Object.assign(s.approaches[0], { moves: 'TR', ntor: true });
	Object.assign(s, { crosswalks: [{ leg: 1, phase: 2, a: [8, 0, 5], b: [8, 0, -5], w: 3, len: 10 }], peds: [{ leg: 1, phase: 2, pole: 1, face: [0, 1], button: true }] });
	for (const k of [2, 6]) s.phases[k] = { ...s.phases[2], walk: 7, fdw: 10, lead: 4 };
	change(s);
	expect(what, checkLead(s, legs), rule && 'house', rule);
};
early('an early walk', null, () => {});
early('an early walk of 2 s', '4I.06', (s) => { s.phases[2].lead = s.phases[6].lead = 2; });
early('a walk that is over before the green', '4I.06', (s) => { s.phases[2].lead = s.phases[6].lead = 8; });
early('an early walk that the cars across do not wait for', '4I.06', (s) => { delete s.phases[6].lead; });
early('turns on red into an early walk', '2B.60', (s) => { s.approaches[0].ntor = false; });
early('an early walk nobody can hear of', '4I.06', (s) => { s.peds[0].button = false; });
n++;
if (leadFor(8) !== 3 || leadFor(20) !== 5 || leadFor(39) !== 7) { bad++; console.log('FAIL  the length of an early walk by the length of its crosswalk'); }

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
	return { net, crossings, signs: plan, line: { ...signs.LINE }, words: [{ where: 'Test Street', text: ['BUS', 'ONLY'], at: [0, 12] }], busLanes: [{ e: edges[0], sign: true, word: true, last: true, ends: 'R3-12g' }], unmarked: [] };
};
const street = (what, level, rule, change) => { const t = town(); change(t); expect(what, signs.check(t), level, rule); };
const drop = (t, code) => { t.signs.splice(t.signs.findIndex((q) => q.code === code), 1); };
expect('good streets', signs.check(town()));
street('a corner without its STOP sign', 'must', '2B.18', (t) => drop(t, 'R1-1'));
street('an all-way stop that does not say so', 'must', '2B.04', (t) => drop(t, 'R1-3P'));
street('a STOP sign on the left', 'must', '2B.18', (t) => { t.signs[0].side *= -1; });
street('a small STOP sign before two lanes', 'must', '2B.03', (t) => { t.signs[0].leg.e.ends[0].lanes.push({}); });
street('a sign 6 ft up', 'must', '2A.15', (t) => { t.signs[0].up -= 0.3; });
street('a STOP sign with its back to the traffic', 'must', '2A.17', (t) => { t.signs[0].f = t.signs[0].f.map((v) => -v); });
street('a speed limit with its back to the traffic', 'must', '2A.17', (t) => { const q = t.signs.find((k) => k.code.startsWith('R2-1')); q.f = q.f.map((v) => -v); });
const flag = (t, f) => { t.net.lanes = [{ pts: [[8, 1.7], [392, 1.7]] }, { pts: [[392, -1.7], [8, -1.7]] }]; t.hung = [{ code: 'bus', up: 2.48, w: 0.46, h: 0.66, p: [100, 4], f, where: 'a bus stop' }]; };
street('a bus stop flag with its back to the traffic', 'must', '2A.17', (t) => flag(t, [1, 0]));
{ const t = town(); flag(t, [-1, 0]); expect('a bus stop flag that faces the traffic', signs.check(t)); }
street('a STOP sign turned 20 degrees away', 'should', '2A.17', (t) => { const [x, z] = t.signs[0].f, a = 20 * Math.PI / 180; t.signs[0].f = [x * Math.cos(a) - z * Math.sin(a), x * Math.sin(a) + z * Math.cos(a)]; });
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
street('the sign of a lane for shared cars where a bus lane ends', 'must', '2G.07', (t) => { t.busLanes[0].ends = 'R3-12c'; });
street('BUS LANE ENDS a size too small', 'must', '2G.03', (t) => { flag(t, [-1, 0]); Object.assign(t.hung[0], { code: 'R3-12g', w: 24 * 0.0254, h: 28.8 * 0.0254 }); });
street('a speed limit drawn out of its shape', 'must', '2A.07', (t) => { const q = t.signs.find((k) => k.code === 'R2-1'); q.w = 30 * 0.0254; q.h = 36 * 0.0254; });
street('a number that has no face', 'must', '2A.07', (t) => { t.signs.find((k) => k.code === 'R2-1').text = '72'; });
street('a bus lane that just stops', 'must', '2G.07', (t) => { t.busLanes[0].ends = false; });
// ---------------------------------------------------------------- parking
/** Two blocks downtown with a hydrant and a bus stop, laid out as the build does it, and one without room to park. */
const curbs = () => {
	const E = (id, name, cls, strip, os) => ({ id, name, cls, district: 'downtown', a: 0, b: 1, len: 220, path: new Path([[0, id * 100], [220, id * 100]]), sec: { n: 1, w: 3.3, c: 0, os, strip, verge: 0, walk: 3.2, mph: 25 }, ends: [0, 1].map(() => ({ cut: 7, xw: [8, 11], stop: 12.3, L: 0, T: 0, lanes: [{}] })) });
	const edges = [E(0, 'Test Street', 'core', 'park', 2.4), E(1, 'Trial Street', 'main', 'park', 2.4), E(2, 'Proof Street', 'minor', 'bike', 1.5), ...[3, 4, 5, 6].map((i) => E(i, 'Sample Street', 'core', 'park', 2.4))], taken = [];
	const net = { edges, nodes: [{ ctl: 'signal' }, { ctl: 'signal' }] };
	const P = parking.plan({ net, width, centre, isBridge: () => false, roadY: () => 0, KERB: 0.15, transit: { stops: [{ e: 0, dir: 0, zone: [40, 67] }] }, water: { pipes: [{ e: 0 }, { e: 1 }], hydrants: [[100, 0, 6.5, 0, -1, 0, 0, 0, 0, 100], [110, 0, 106.5, 0, -1, 1, 0, 0, 0, 110]] }, taken: (p, r = 0.6) => taken.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < r), keep: (p) => taken.push(p) });
	parking.draw(P, parking.fonts());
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
curb('a parking sign turned away', 'must', '2A.17', (P) => { P.posts[0].f = P.posts[0].f.map((v) => -v); });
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

// What California adds, on the same signal and streets. Merrimack's pack must not ask for any of it.
const CA = packOf('ca');
const onCa = (what, level, rule, change) => { const s = signal(); change(s); expect(what, check(s, CA), level, rule); expect(`${what}, elsewhere`, check(s).filter((f) => f.rule.startsWith('CA'))); };
expect('a good signal in California', check(signal(), CA));
onCa('a 25 mph street timed for 32', 'must', 'CA 4F.17', (s) => { s.approaches[0].mph = 25; const [y] = kinematic(32, 80); s.phases[2].v85 = 32; s.phases[2].yellow = Math.ceil(y * 10) / 10; });
onCa('a U-turn into those with a green arrow', 'must', 'CA 4F.01', (s) => { s.approaches[0].rightArrow = true; s.approaches.push({ ...s.approaches[0], heading: [-1, 0], rightArrow: false, uturn: true }); });
onCa('an arm 16 ft up', 'should', 'CA 4D.09', (s) => { s.poles[0].arms[0].y = 16 * FT + 0.55; });
onCa('no more time where people walk slowly', 'should', 'CA 4I.06', (s) => { s.slow = true; s.crosswalks[0].len = 3.4 * FT * (10 + s.phases[4].yellow + s.phases[4].red); });
{
	const s = signal();
	s.poles[0].arms = [{ dir: [-1, 0], y: 6 }];
	expect('the rules of Massachusetts stay there', check(s, CA).filter((f) => f.rule.startsWith('MA')));
}
const streetCa = (what, level, rule, change) => { const t = { ...town(), pack: { ...CA } }; change(t); expect(what, signs.check(t), level, rule); };
expect('good streets in California', signs.check({ ...town(), pack: CA }));
const walked = (t, k, paint) => { const l = t.net.nodes[0].legs[k]; l.e.ends[0].xw = [6.7, 9.8]; l.e.ends[0].stop = 11.05; l.e.ends[0].paint = paint; return l; };
streetCa('a white crosswalk beside a school', 'must', 'CA 7C.01', (t) => { t.net.nodes[0].school = true; walked(t, 0, undefined); });
streetCa('a yellow one that nothing stops traffic for', 'must', 'CA 7B.03', (t) => { t.net.nodes[0].school = true; walked(t, 1, 'paint_yellow').stops = false; });
streetCa('lines of a crosswalk 11.8 in wide', 'must', 'CA 7C.01', (t) => { t.pack.walkLine = 0.3; });
streetCa('a stop line at the track 23.6 in wide', 'must', 'CA 8C.03', (t) => { t.pack.railStop = 0.6; });
streetCa('a STOP sign at gates', 'must', 'CA 8B.04', (t) => { t.crossings[0].e = t.net.edges[0]; t.signs.push({ ...t.signs.find((q) => q.code === 'R1-1'), e: t.net.edges[0], s: 192 }); });
{
	// The signs of so fast a street are another matter.
	const t = { ...town(), pack: CA }, l = walked(t, 1, undefined);
	l.stops = false; l.e.vol = 20000; l.e.sec.mph = 45; l.e.sec.n = 3;
	expect('a crosswalk across a fast, wide, busy street', signs.check(t).filter((f) => f.rule.startsWith('CA')), 'should', 'CA 3C.02');
}

// ---------------------------------------------------------------- schools
/** A school beside a street of 35 mph with the all-way stop as its crossing, as the build plans it. `mph` for the street. */
const learned = (pack, mph = 35) => {
	const t = town(), taken = [];
	for (const e of t.net.edges) e.sec.mph = mph;
	t.crossings = []; delete t.net.edges[0].rail;
	const zones = [schools.zoneOf(t.net, pack, { id: 'school', name: 'Trial School', e: t.net.edges[0], a: 60, b: 130 })];
	t.signs = signs.plan({ net: t.net, crossings: [], zones, roadY: () => 0, isBridge: () => false, KERB: 0.15, taken: (p, r) => taken.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < r), keep: (p) => taken.push(p) });
	schools.paint({ zones, word: () => {}, words: t.words, pack });
	return { ...t, zones, pack };
};
const MA = packOf('ma');
const part = (t, role, code) => { const q = t.signs.find((k) => k.role === role && k.code.startsWith(code)); if (!q) throw new Error(`no ${code} at the ${role} of the test zone`); return q; };
const takeOff = (t, role, code) => t.signs.splice(t.signs.indexOf(part(t, role, code)), 1);
const school = (what, level, rule, change, pack = MA, mph = 35) => { const t = learned(pack, mph); change(t); expect(what, signs.check(t), level, rule); };
const schoolCa = (what, level, rule, change, mph = 35) => school(what, level, rule, change, CA, mph);
expect('a good school zone', signs.check(learned(MA)));
expect('a good one in California', signs.check(learned(CA)));
expect('and one in California where 25 is the limit anyway', signs.check(learned(CA, 25)));
school('a school sign of 30 in', 'must', '7B.01', (t) => { const q = part(t, 'ahead', 'S1-1'); q.w *= 30 / 36; q.h *= 30 / 36; });
school('small signs on a fast street of four lanes', 'should', '7B.01', (t) => { t.zones[0].big = true; });
school('a lower limit that nothing says', 'must', '7B.05', (t) => takeOff(t, 'limit', 'S5-1'));
school('a number that is not that of the zone', 'must', '7B.05', (t) => { part(t, 'limit', 'S5-1').text = '25'; });
school('a zone that does not end', 'must', '7B.05', (t) => takeOff(t, 'end', 'S5-3'));
school('a zone that nobody announces', 'must', '7B.05', (t) => takeOff(t, 'ahead', 'S1-1'));
school('a school sign right before the lower limit', 'must', '7B.05', (t) => { const q = part(t, 'ahead', 'S1-1'); q.u = part(t, 'limit', 'S5-1').u - q.way * 30; });
school('WHEN FLASHING, and no beacon', 'must', '7B.05', (t) => { t.zones[0].ways[0].begin.beacon = null; });
school('a drop of 15 mph unannounced', 'should', '7B.05', (t) => takeOff(t, 'drop', 'S4-5'));
school('25 ahead, and then 20', 'must', '7B.05', (t) => { part(t, 'drop', 'S4-5').text = '25'; });
school('a zone that begins at the school', 'should', '7B.05', (t) => { const q = part(t, 'limit', 'S5-1'); q.u = q.way > 0 ? t.zones[0].lo - 20 : t.zones[0].hi + 20; });
school('a zone that ends before the crossing', 'must', '7B.05', (t) => { const q = t.signs.find((k) => k.role === 'end' && k.way < 0 && k.code.startsWith('S5-3')); q.u = 40; });
school('the limit that follows, wrong', 'must', '2B.21', (t) => { part(t, 'end', 'R2-1').text = '45'; });
school('a red beacon', 'must', '4S.04', (t) => { t.zones[0].ways[0].begin.beacon.color = 'red'; });
school('a beacon with 10 in lenses', 'must', '4S.01', (t) => { t.zones[0].ways[0].begin.beacon.lens = 0.254; });
school('a beacon in its sign', 'must', '4S.01', (t) => { for (const h of t.zones[0].ways[0].begin.beacon.heads) h[1] = 3; });
school('a beacon 4 in over its sign', 'should', '4S.01', (t) => { for (const h of t.zones[0].ways[0].begin.beacon.heads) h[1] -= 0.2; });
school('a beacon 6 ft up', 'must', '4D.09', (t) => { t.zones[0].ways[0].begin.beacon.heads[0][1] = 2; });
school('a beacon over the curb', 'should', '4D.10', (t) => { t.zones[0].ways[0].begin.beacon.clear = 0.25; });
school('two beacons that flash at once', 'must', '4S.04', (t) => { t.zones[0].ways[0].begin.beacon.turns = false; });
school('SCHOOL in yellow, outside California', 'must', '3B.20', (t) => { t.zones[0].ways[0].word.mat = 'paint_yellow'; });
school('SCHOOL in letters of 5 ft', 'should', '3B.20', (t) => { t.zones[0].ways[0].word.tall = 5 * FT; });
school('SCHOOL over two lanes in letters of 8 ft', 'should', '7C.02', (t) => { t.zones[0].ways[0].word.wide = 5; });
schoolCa('WHEN FLASHING in California', 'must', 'CA 7B.05', (t) => { Object.assign(part(t, 'limit', 'R2-1'), { code: 'S5-1', text: '20' }); });
schoolCa('a limit that does not say when', 'must', '7B.05', (t) => takeOff(t, 'limit', 'S4-2P'));
schoolCa('a limit that does not say it is for a school', 'must', '7B.05', (t) => takeOff(t, 'limit', 'S4-3P'));
schoolCa('a SCHOOL plaque alone', 'must', 'CA 7B.02', (t) => { takeOff(t, 'limit', 'R2-1'); });
schoolCa('a school sign that does not say AHEAD', 'must', 'CA 7B.05', (t) => takeOff(t, 'ahead', 'W16-9P'));
schoolCa('SCHOOL in white in California', 'must', 'CA 7C.02', (t) => { t.zones[0].ways[0].word.mat = 'paint_white'; });
schoolCa('SCHOOL over two lanes in California', 'must', 'CA 7C.02', (t) => { t.zones[0].ways[0].word.wide = 5; });
schoolCa('letters of 7 ft in California', 'must', 'CA 7C.02', (t) => { t.zones[0].ways[0].word.tall = 7 * FT; });
schoolCa('a quiet street without its school sign', 'must', 'CA 7B.02', (t) => takeOff(t, 'school', 'S1-1'), 25);
schoolCa('one whose sign has no plaque', 'must', 'CA 7B.02', (t) => takeOff(t, 'school', 'S4-3P'), 25);

// The signs of streets with a median, on the test district's own streets.
const { buildNetwork } = await import('./network.mjs');
const { default: SW } = await import('./maps/southwest_test.mjs');
const wide = (open) => {
	const net = buildNetwork({ ...SW.makePlan(SW.seed), bikes: SW.bikes, pack: SW.pack }), taken = [];
	return { net, crossings: [], signs: signs.plan({ net, crossings: [], roadY: () => 0, isBridge: () => false, KERB: 0.15, open, taken: (p, r) => taken.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < r), keep: (p) => taken.push(p) }) };
};
const median = (what, level, rule, change) => { const t = wide(); change(t); expect(what, signs.check(t).filter((f) => /^2[ABC]/.test(f.rule)), level, rule); };
const first = (t, test) => { const q = t.signs.find(test); if (!q) throw new Error('the test district has no such sign'); return q; };
const without = (t, test) => { t.signs.splice(t.signs.indexOf(first(t, test)), 1); };
expect('good streets with a median', signs.check(wide()).filter((f) => f.level === 'must'));
{
	// Houses that hide every place on the divided street itself: the near ones then stand on the street that comes up to it.
	const near = (t) => t.signs.filter((q) => q.code.startsWith('R6-1') && q.corner === 'near'), t = wide((q) => q.corner !== 'near' || q.e === q.toward.e), moved = near(t).filter((q) => q.e === q.toward.e).length;
	expect('one-way signs moved out from behind a house', [...signs.check(t).filter((f) => f.level === 'must'), ...(moved && near(t).length === near(wide()).length ? [] : [{ level: 'must', rule: '2B.49', text: `${moved} moved of ${near(t).length}` }])]);
}
median('a crossing that tells nobody which way', 'must', '2B.49', (t) => without(t, (q) => q.code.startsWith('R6-1') && q.corner === 'near'));
median('a one-way sign that points the wrong way', 'must', '2B.49', (t) => { first(t, (q) => q.code.startsWith('R6-1') && q.corner === 'far').dir *= -1; });
median('a one-way sign for one lane before two', 'must', '2B.03', (t) => { first(t, (q) => q.code === 'R6-1 48').w = 36 * 0.0254; });
median('a left turn that is not allowed and does not say so', 'must', '2B.26', (t) => without(t, (q) => q.code.startsWith('R3-2') && !q.code.startsWith('R3-27') && q.node.opening === 'left_in'));
median('a way straight on that is not there', 'must', '2B.26', (t) => without(t, (q) => q.code.startsWith('R3-27')));
median('a Keep Right sign 60 ft back', 'must', '2B.39', (t) => { const q = first(t, (k) => k.code === 'R4-7'); q.s += (q.nose.end === 0 ? 1 : -1) * 18; });
median('a narrow Keep Right sign on a wide median', 'must', '2B.39', (t) => { first(t, (q) => q.code === 'R4-7c').median = 3.8; });
median('a Keep Right sign that looks away', 'must', '2B.39', (t) => { const q = first(t, (k) => k.code === 'R4-7'); q.f = q.f.map((v) => -v); });
median('a marker 8 in wide', 'must', '2C.70', (t) => { first(t, (q) => q.code === 'OM3-L').w = 0.2; });
median('a marker 2 ft up', 'should', '2C.70', (t) => { first(t, (q) => q.code === 'OM3-L').up = 1.07; });

// A track that only signs guard, a street through a wash and a signal between two corners.
const guarded = () => {
	const net = buildNetwork({ ...SW.makePlan(SW.seed), bikes: SW.bikes, pack: SW.pack }), taken = [], [one, two] = ['Berth One', 'Drayage Road'].map((name) => net.edges.find((e) => e.name === name));
	const crossings = [one, two].map((e) => { const s = e.len * 0.6; return (e.rail = { e, s, p: e.path.at(s), passive: true }); }), dip = net.edges.find((e) => e.name === 'Yucca Flat Drive');
	const waters = [{ how: 'dip', e: dip, s: dip.len * 0.4, w: { name: 'Test Wash', top: 32, half: 12 } }];
	return { net, crossings, waters, signs: signs.plan({ net, crossings, waters, roadY: () => 0, isBridge: () => false, KERB: 0.15, taken: (p, r) => taken.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < r), keep: (p) => taken.push(p) }) };
};
const track = (what, level, rule, change) => { const t = guarded(); change(t); expect(what, signs.check(t).filter((f) => /^(8|2B.03|2C.34|3B.19|4D)/.test(f.rule)), level, rule); };
expect('a good crossing without lights', signs.check(guarded()).filter((f) => f.level === 'must' || /^(8B|2C.34|4D|3B.19)/.test(f.rule)));
track('an approach without its crossbuck', 'must', '8B.03', (t) => without(t, (q) => q.code === 'R15-1'));
track('a crossbuck without YIELD', 'must', '8B.04', (t) => without(t, (q) => q.code === 'R1-2'));
track('YIELD on a post of its own, away from the crossbuck', 'must', '8B.04', (t) => { const q = first(t, (k) => k.code === 'R1-2'); q.p = [q.p[0] + 9, q.p[1]]; });
track('a crossbuck on the left', 'must', '8B.04', (t) => { first(t, (q) => q.code === 'R15-1').side *= -1; });
track('YIELD for one lane before two', 'must', '2B.03', (t) => { first(t, (q) => q.code === 'R1-2 36').w = 30 * 0.0254; });
track('a crossing without lights and without a warning', 'must', '8B.06', (t) => { t.crossings[0].signs = []; });
track('a wash that nothing warns of', 'should', '2C.34', (t) => without(t, (q) => q.code === 'W8-18'));
track('a yield line of small triangles', 'should', '3B.19', (t) => { t.line = { ...signs.LINE, yield: { base: 0.2, gap: 0.2 } }; });
track('a crosswalk signal 200 ft from another', 'should', '4D.01', (t) => { const a = t.net.nodes.find((k) => k.crossing), b = t.net.nodes.find((k) => k.ctl === 'signal' && k !== a); a.p = [b.p[0] + 60, b.p[1]]; });

// Names of streets: over the road at a signal, and on top of a STOP sign.
const street_ = (name, n, mph, cls = 'minor') => ({ name, cls, sec: { n, mph } });
const named = () => {
	const s = signal(), own = { d: [0, 1], e: street_('Test Street', 1, 30) }, other = { d: [1, 0], e: street_('North Trial Avenue', 2, 45, 'major') }, legs = [own, other], over = (p) => (p[0] < 5 && p[1] < 5 ? Math.min(5 - p[0], 5 - p[1]) : 0);
	s.legs = legs; s.poles[0].arms[0] = { ...s.poles[0].arms[0], len: 8, phase: 2, street: 'North Trial Avenue' }; s.heads.forEach((h) => { h.u += 1; });
	names.overhead(s, legs);
	const posts = names.onStop({ e: own.e, p: [6, 6] }, own, other, 2.96, over).map((q) => ({ ...q, p: [6, 6], y: 0, where: 'Test Street' }));
	return { s, posts, opts: { over, wires: [] } };
};
const naming = (what, level, rule, change) => { const t = named(); change(t); expect(what, names.check([t.s], t.posts, t.opts), level, rule); };
naming('good street names', undefined, undefined, () => {});
naming('10 in letters over the road', 'house', '2D.45', (t) => { t.s.poles[0].arms[0].sign.c = 10; });
naming('4 in letters toward a street with more lanes', 'house', '2D.45', (t) => { t.posts[0].c = 6; });
naming('4 in letters toward a street of 30 mph', 'house', '2D.45', (t) => { t.posts[1].c = 4; });
naming('a name too long for its plate', 'must', '2D.45', (t) => { t.posts[0].w *= 0.7; });
naming('Avenue in full', 'should', '2D.45', (t) => { t.posts[1].t = 'N Trial Avenue'; t.posts[1].w = 3.2; t.posts[1].o = t.posts[1].o * 1.5; });
naming('a name 16 ft over the road', 'must', '2A.15', (t) => { t.s.poles[0].arms[0].sign.y = 16 * FT + 0.3; });
naming('a name before a signal head', 'house', '2A.16', (t) => { t.s.poles[0].arms[0].sign.u += 2.5; });
naming('a name in a wire', 'house', '2A.16', (t) => { t.opts.wires = [[[6, 40], 3.8, [6, -30], 3.8]]; });
naming('a name that hangs over the lane', 'must', '2A.15', (t) => { t.posts[1].p = [5.3, 4]; t.posts[1].o = 0; });
naming('an arm with no name', 'must', '2D.45', (t) => { delete t.s.poles[0].arms[0].sign; });
naming('the name of a ramp', 'house', '2D.45', (t) => { t.s.legs[1].e.cls = 'ramp'; });
for (const [e, want] of [[street_('A', 2, 45), 8], [street_('A', 2, 40), 6], [street_('A', 1, 45), 6], [street_('A', 1, 30), 6], [street_('A', 1, 25, 'local'), 4], [street_('A', 1, 25, 'collector'), 6]]) { n++; if (names.letters(e) !== want) { bad++; console.log(`FAIL  ${names.letters(e)} in letters, ${want} wanted`); } }
for (const [a, b] of [['West Webster Street', 'W Webster St'], ['North Street', 'North St'], ['Mill Road', 'Mill Rd'], ['Canal Way', 'Canal Way'], ['Sunset Trail', 'Sunset Tr']]) { n++; if (names.short(a) !== b) { bad++; console.log(`FAIL  ${a} is ${names.short(a)}`); } }

// A driver on a straight street of 25 mph, and a sign at its curb: what may stand before it and what may not.
const road = (code, ...things) => {
	const L = { edge: 0, dir: 0, pts: Array.from({ length: 21 }, (_, i) => [i * 6, 1.7]) }, z = signs.SIGNS[code];
	const v = sight({ net: { edges: [{ sec: { mph: 25 } }], lanes: [L] }, roadY: () => 0, stop: signs.AHEAD });
	v.watch({ code, p: [118, 5.5], f: [-1, 0], y: 0.15, up: z.up, w: z.w, h: z.h });
	return { v, found: seen(v.look(things).blocked) };
};
const oak = girth(prefabs(styleOf('newengland').prefabs, {}).tree_oak);
expect('a STOP sign with nothing before it', road('R1-1').found);
expect('a lamp 2 m before a STOP sign', road('R1-1', pole('lamp', [116, 5.3], 0.15, 0.1)).found, 'must', '2A.19');
expect('the same before a speed limit', road('R2-1', pole('lamp', [116, 5.3], 0.15, 0.1)).found, 'should', '2A.19');
expect('a lamp 25 m before it', road('R1-1', pole('lamp', [93, 5.1], 0.15, 0.1)).found);
expect('a lamp behind it', road('R1-1', pole('lamp', [119.5, 5.5], 0.15, 0.1)).found);
expect('a cabinet that comes up to its foot', road('R1-1', slab('cabinet', [115, 5.3], 0.15, [0, -1], 0.4, 0.4, 0, 1.5)).found);
expect('a cabinet as high as the sign', road('R1-1', slab('cabinet', [115, 5.3], 0.15, [0, -1], 0.4, 0.4, 0, 2.8)).found, 'must', '2A.19');
expect('two thin poles that hide it together', road('R1-1', pole('pole', [116, 5.25], 0.15, 0.05), pole('pole', [115.9, 5.5], 0.15, 0.05)).found, 'must', '2A.19');
expect('a tree with its trunk before it', road('R1-1', round('tree_oak', [112, 5.2], 0.15, oak)).found, 'must', '2A.19');
expect('a tree across the street', road('R1-1', round('tree_oak', [100, -7], 0.15, oak)).found);
for (const [what, x, hides] of [['a pole 2 m before a sign that is watched', 116, true], ['one 25 m before it', 93, false]]) { n++; if (road('R1-1').v.hides(pole('pole', [x, 5.3], 0.15, 0.15)) !== hides) { bad++; console.log(`FAIL  ${what}: ${hides ? 'may' : 'may not'} stand there`); } }

// The words on the pavement: each letter is whole but for its round ends, one stem is a quarter of its width, and a crossbar four times as thick,
// or a driver who sees it from so low cannot read it.
for (const word of ['SCHOOL', 'BUS', 'STOP', 'ONLY']) for (const way of [0, 1]) for (const [i, c] of [...word].entries()) {
	const parts = []; lettering((e, a, b, l, r) => parts.push([a, b, l, r]))({ age: 0 }, 100, 0, way, c);
	const at = (s) => parts.filter(([a, b]) => s > a && s < b).reduce((t, [, , l, r]) => t + r(s) - l(s), 0), all = Array.from({ length: 480 }, (_, k) => at(100 + (way ? -1 : 1) * (k + 0.5) * 0.005));
	const lost = all.slice(8, -8).filter((w) => w < 0.09).length, thick = all.filter((w) => w > 0.24).length * 0.005, turned = parts.some(([a, b, l, r]) => b <= a || r((a + b) / 2) <= l((a + b) / 2));
	n++; if (lost || turned || (/[SCHOLBPT]/.test(c) && thick < 0.25)) { bad++; console.log(`FAIL  the ${c} of ${word} (${i}), way ${way}: ${lost} gaps, bars of ${thick.toFixed(2)} m`); }
}

// ---------------------------------------------------------------- flashers over a STOP sign
/** Two streets that cross, one of 35 mph that goes on and one that stops, with four heads under one hanger in the middle. */
const flasher = (allway = false) => {
	const legs = [['northbound', [0, -1]], ['eastbound', [1, 0]], ['southbound', [0, 1]], ['westbound', [-1, 0]]];
	const approaches = legs.map(([bound, heading], leg) => ({ leg, bound, heading, stop: [-heading[0] * 8, 0, -heading[1] * 8], mph: 35, stops: allway || leg % 2 === 1, lanes: [{ o: 1.7 }] }));
	return {
		name: 'Test Street at Trial Avenue', rate: 55, lit: 0.5, approaches,
		poles: [{ p: [-9, 0, -9] }, { p: [9, 0, 9] }],
		hangers: [{ on: [0, 6.2, 0], drop: 0.7, faces: approaches.map((a) => ({ leg: a.leg, c: a.stops ? 'R' : 'Y', circuit: a.stops ? 1 : 0, size: 12 })) }],
	};
};
const over = (what, level, rule, change, allway = false, ctx = {}) => { const b = flasher(allway); change(b); expect(what, beacons.check(b, ctx), level, rule); };
expect('a good flasher over a street that stops', beacons.check(flasher()));
expect('a good flasher over an all-way stop', beacons.check(flasher(true)));
const face = (b, leg) => b.hangers[0].faces.find((f) => f.leg === leg);
over('yellow at an all-way stop', 'must', '4S.02', (b) => { face(b, 0).c = 'Y'; }, true);
over('yellow all round an all-way stop', 'must', '4S.02', (b) => { for (const f of b.hangers[0].faces) f.c = 'Y'; }, true);
over('yellow toward a street that stops', 'must', '4S.02', (b) => { face(b, 1).c = 'Y'; });
over('red toward a street that does not stop', 'must', '4S.02', (b) => { face(b, 0).c = 'R'; });
over('red where the STOP sign is missing', 'must', '4S.02', () => {}, true, { stops: (leg) => leg !== 2 });
over('yellow toward two streets that cross', 'must', '4S.02', (b) => { b.approaches[1].stops = false; face(b, 1).c = 'Y'; });
over('an approach without a face', 'must', '4S.02', (b) => { b.hangers[0].faces.pop(); });
over('green on a flasher', 'must', '4S.02', (b) => { face(b, 0).c = 'G'; });
over('red and yellow toward one approach', 'must', '4S.02', (b) => { b.hangers[0].faces.push({ leg: 1, c: 'Y', circuit: 0, size: 12 }); });
const second = (circuit, down = 0) => (b) => { const [x, y, z] = b.hangers[0].on; b.hangers.push({ on: [x, y - down, z - 1.6], drop: 0.7, faces: [{ leg: 1, c: 'R', circuit, size: 12 }] }); };
over('two reds side by side in turn', 'must', '4S.02', second(0));
over('two reds side by side together', null, null, second(1));
over('two reds one over the other in turn', null, null, second(0, -0.7));
over('a flasher at a signal', 'must', '4S.02', () => {}, false, { control: 'signal' });
over('45 flashes a minute', 'must', '4S.01', (b) => { b.rate = 45; });
over('65 flashes a minute', 'must', '4S.01', (b) => { b.rate = 65; });
over('lit for a third of the time', 'must', '4S.01', (b) => { b.lit = 0.33; });
over('lit for three quarters of it', 'must', '4S.01', (b) => { b.lit = 0.75; });
over('lit for two thirds of it', null, null, (b) => { b.lit = 2 / 3; });
over('a lens of 10 in', 'must', '4S.01', (b) => { face(b, 0).size = 10; });
over('an 8 in lens on a street of 35 mph', null, null, (b) => { face(b, 0).size = 8; });
over('an 8 in lens on a street of 45 mph', 'should', '4S.02', (b) => { b.approaches[0].mph = 45; face(b, 0).size = 8; });
over('an 8 in lens 130 ft on', 'must', '4S.02', (b) => { b.approaches[0].stop[2] = 130 * FT; face(b, 0).size = 8; });
over('heads 14 ft over the road', 'must', '4D.09', (b) => { b.hangers[0].on[1] = 14 * FT + 0.7 + beacons.HALF; });
over('heads far too high', 'should', '4D.09', (b) => { b.hangers[0].on[1] = 9; for (const a of b.approaches) a.stop = [-a.heading[0] * 14, 0, -a.heading[1] * 14]; });
over('a head far beside its lane', 'should', '4D.07', (b) => { for (const a of b.approaches) a.lanes = [{ o: 6 }]; });
over('a head behind the stop line', 'must', '4S.02', (b) => { b.approaches[0].stop[2] = -1; });
over('a pole in the road', 'must', '4S.02', () => {}, false, { paved: (p) => (p[0] < 0 ? 0.4 : -1) });

// ---------------------------------------------------------------- crossings in the middle of a block
/** One long street between two signals, `n` lanes each way, with a crossing chosen for the store beside it, or one of a trail. */
const long = ({ n = 1, mph = 30, vol = 12000, c = 0, trail = false } = {}) => {
	const lanes = Array.from({ length: n }, () => ({ mv: 'T' })), end = () => ({ cut: 8, stop: 12, xw: [8.5, 11.5], c, lanes, L: 0, T: 0 }), e = { id: 0, a: 0, b: 1, name: 'Long Street', cls: 'major', mph, vol, path: new Path([[0, 0], [700, 0]]), len: 700, ends: [end(), end()], sec: { n, w: 3.3, c, os: 0.6, mph, verge: 1.5, walk: 1.6, strip: 'curb' }, drives: [] };
	const node = (x, end_) => { const legs = [{ e, end: end_, d: [end_ ? -1 : 1, 0], cut: 8, in: true, out: true }, { e: { ...e, id: 1 }, end: 0, d: [0, 1], cut: 8 }, { e: { ...e, id: 2 }, end: 0, d: [0, -1], cut: 8 }]; return { p: [x, 0], ctl: 'signal', legs }; };
	const net = { edges: [e], nodes: [node(0, 0), node(700, 1)] }, posts = [];
	const list = midblock.plan({ net, want: trail ? {} : { signs: 1, rrfb: 1, hybrid: 1 }, trails: trail ? [{ e, s: 300 }] : [], draws: [{ p: [330, 20], much: 3, far: 200 }], ahead: signs.AHEAD, SIGNS: signs.SIGNS, roadY: () => 0, isBridge: () => false, KERB: 0.15, taken: (p, r) => posts.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < r), keep: (p) => posts.push(p) });
	if (list.length !== 1) throw new Error(`${list.length} crossings on the test street`);
	return { net, list, x: list[0], bar: { ...midblock.BAR } };
};
const across = (what, level, rule, change, how) => { const t = long(how); change(t); expect(what, midblock.check(t), level, rule); };
const at = (t, code, role = 'curb') => { const q = t.x.signs.find((k) => k.code.startsWith(code) && k.role === role); if (!q) throw new Error(`no ${code} at the ${role} of the test crossing`); return q; };
const strip = (t, q) => { t.x.signs = t.x.signs.filter((k) => !q(k)); };
const WIDE = { n: 2, mph: 40, vol: 21000, c: 1.8 }, FOUR = { ...WIDE, mph: 35 }, QUIET = { mph: 25, vol: 2500 };
expect('a good crossing with beacons', midblock.check(long()));
expect('a good one over four lanes with an island', midblock.check(long(WIDE)));
expect('a good one on a quiet street, with signs alone', midblock.check(long(QUIET)));
expect('a good one of a trail', midblock.check(long({ trail: true })));
expect('a good one of a trail over four lanes', midblock.check(long({ ...WIDE, trail: true })));
expect('the level of each', ['signs', 'rrfb', 'hybrid'].every((k, i) => long([QUIET, {}, WIDE][i]).x.level === k) ? [] : [{ level: 'must', rule: 'house', text: 'not the one for its street' }]);
across('a crosswalk 5 ft wide', 'must', '3C.03', (t) => { t.x.wide = 5 * FT; t.x.ramp = 0.7; });
across('one of 7 ft on a street of 40 mph', 'must', '3C.03', (t) => { t.x.wide = 7 * FT; t.x.ramp = 1; }, WIDE);
across('a ramp wider than its crosswalk', 'must', '3C.03', (t) => { t.x.ramp = 2; });
across('signs alone on a fast street', 'should', '3C.02', (t) => { t.x.beacon = false; }, FOUR);
{
	// Hybrid beacons, Chapter 4J.
	const hy = (what, level, rule, change) => across(`hybrid beacon: ${what}`, level, rule, (t) => change(t.x.signal, t.x, t), WIDE);
	hy('one face for one way', 'must', '4J.02', (q) => { q.heads.pop(); });
	hy('an ordinary face', 'must', '4J.02', (q) => { q.heads[0].type = 'three'; });
	hy('no stop line', 'must', '4J.02', (q, x) => { x.lines.pop(); });
	hy('a stop line 56 ft from the crosswalk', 'should', '3B.19', (q, x) => { x.lines[0].s = x.s - x.wide / 2 - 17; });
	hy('a stop line right under the faces', 'must', '4D.08', (q, x) => { x.lines[0].s = x.s - x.wide / 2 - 2; });
	hy('faces 13 ft up', 'must', '4D.09', (q) => { q.poles[0].arms[0].y = 4.3; });
	hy('faces side by side', 'must', '4D.10', (q) => { q.heads[1].u = q.heads[0].u + 1; });
	hy('two seconds of yellow', 'should', '4F.17', (q) => { q.phases[2].yellow = 2; });
	hy('no walk signal at one end', 'must', '4J.02', (q) => { q.peds.pop(); });
	hy('nothing to press', 'must', '4J.02', (q) => { q.peds[0].button = false; });
	hy('no time to get over', 'must', '4I.06', (q) => { q.phases[4].fdw = 5; });
	hy('a stop line without its sign', 'should', '2B.59', (q, x, t) => strip(t, (k) => k.role === 'stop'));
	hy('a sign that says yield', 'must', '2B.19', (q, x) => { x.signs.push({ ...x.signs[0], code: 'R1-5', role: 'yield' }); });
	expect('hybrid beacon: a good one over two fast lanes each way', midblock.check(long({ ...WIDE, c: 0 })));
}
across('beacons right before a signal', 'must', '4L.01', (t) => { t.x.s = 687; for (const q of [...t.x.signs, ...t.x.posts]) q.s += 687 - t.x.s; });
across('no sign on the left', 'must', '4L.02', (t) => strip(t, (q) => q.hand === 'left'));
across('no sign on the right of a quiet street', 'must', '2C.55', (t) => strip(t, (q) => q.hand === 'right'), QUIET);
across('no arrow under the sign', 'must', '2C.55', (t) => strip(t, (q) => q.code === 'W16-7P'));
across('an arrow that points to the sidewalk', 'must', '2C.63', (t) => { at(t, 'W16-7P').arrow = 'R'; });
across('a sign that looks away', 'must', '2A.17', (t) => { const q = at(t, 'W11-2'); q.f = q.f.map((v) => -v); });
across('the walker alone where a trail crosses', 'should', '9C.04', (t) => { at(t, 'W11-15').code = 'W11-2 lime'; }, { trail: true });
across('a sign for a deer', 'must', '4L.01', (t) => { at(t, 'W11-2').code = 'W11-3'; });
across('small signs over four lanes', 'must', '2C.04', (t) => { at(t, 'W11-2').w *= 30 / 36; }, FOUR);
across('a sign a foot from the curb under a beacon', 'should', '4D.10', (t) => { const q = at(t, 'W11-2'); q.hold = q.w / 2 + 0.31; });
across('a yield line without its sign', 'must', '3B.19', (t) => strip(t, (q) => q.role === 'yield'), FOUR);
across('no yield line over four lanes', 'should', '3B.19', (t) => { t.x.lines = []; }, FOUR);
across('YIELD HERE on a street with two lanes', 'must', '2B.19', (t) => { t.x.signs.push({ ...at(t, 'W11-2'), code: 'R1-5', role: 'yield', p: [0, 0] }); });
across('a yield line 60 ft ahead', 'should', '2B.19', (t) => { t.x.lines[0].s -= 10; }, FOUR);
across('YIELD HERE TO PEDESTRIANS at a trail', 'must', '2B.19', (t) => { at(t, 'R1-5d', 'yield').code = 'R1-5'; }, { ...FOUR, trail: true });
across('an island that nothing tells one to keep right of', 'must', '2B.39', (t) => strip(t, (q) => q.role === 'nose'), FOUR);
across('a beacon under the arrow', 'should', '4L.02', (t) => { t.x.posts[0].bar = 2.2; });
across('a beacon 6 ft up', 'must', '4L.02', (t) => { t.x.posts[0].bar = 1.9; });
across('a beacon wider than its sign', 'must', '4L.02', (t) => { t.bar.wide = 1.2; });
across('a button 5 ft up', 'should', '4I.05', (t) => { t.x.posts[0].button.up = 5 * FT; });
across('a button on one side only', 'must', '4L.03', (t) => { t.x.posts[0].button = null; });
across('beacons that stop while people are in the road', 'should', '4L.03', (t) => { t.x.lasts = 8; });
across('red lamps', 'must', '4L.02', (t) => { t.bar.color = 'red'; });
across('lamps of 4 by 2 in', 'must', '4L.02', (t) => { t.bar.lamp = [4 * 0.0254, 2 * 0.0254]; });
across('lamps 5 in apart', 'must', '4L.02', (t) => { t.bar.between = 5 * 0.0254; });
across('a sequence of a second', 'must', '4L.03', (t) => { t.bar.cycle = 1000; });
across('lamps that only take turns', 'must', '4L.03', (t) => { t.bar.flashes = t.bar.flashes.map(([, , a, b], i) => [i % 2 ? 0 : 1, i % 2, a, b]); });
{
	// The shader has the pattern a second time, in its own words: what it lights in each 50 ms has to be the table's.
	const gl = fs.readFileSync(new URL('../../game/shaders/rapid.gdshader', import.meta.url), 'utf8'), cycle = Number(gl.match(/TIME \/ ([\d.]+)\)/)[1]) * 1000, say = gl.match(/bool lit = (.+);/)[1].replace(/int\(which\.x \+ 0\.5\)/g, 'w').replace(/\/ 2/g, '>> 1');
	const lit = new Function('slot', 'w', `return ${say};`), wrong = [];
	for (let slot = 0; slot < 16; slot++) for (const w of [0, 1]) if (lit(slot, w) !== midblock.BAR.flashes.some((q) => q[w] && slot * 50 >= q[2] && slot * 50 < q[3])) wrong.push(`${slot * 50} ms`);
	expect('the lamps in the game flash as the table says', cycle === midblock.BAR.cycle && !wrong.length ? [] : [{ level: 'must', rule: '4L.03', text: `${cycle} ms, not at ${wrong.join(', ')}` }]);
	const gd = fs.readFileSync(new URL('../../game/scripts/signals/solar_kit.gd', import.meta.url), 'utf8'), num = (k) => gd.match(new RegExp(`const ${k} := (?:Vector2\\()?([\\d.]+)(?:, ([\\d.]+))?`)).slice(1).filter(Boolean).map(Number), [bw, bh] = num('BAR'), [lw, lh] = num('BAR_LAMP'), [o] = num('BAR_OUT'), B = midblock.BAR, near = (a, b) => Math.abs(a - b) < 0.001;
	expect('and are as large and as far apart', near(bw * 2, B.wide) && near(bh * 2, B.tall) && near(lw * 2, B.lamp[0]) && near(lh * 2, B.lamp[1]) && near(o * 2 - lw * 2, B.between) ? [] : [{ level: 'must', rule: '4L.02', text: `${[bw, bh, lw, lh, o]}` }]);
}
// ---------------------------------------------------------------- lights on a STOP sign of its own
const IN = FT / 12, R1 = { code: 'R1-1', w: 30 * IN, up: 2.56 };
const above = () => ({ name: 'Test Street at Trial Avenue', bound: 'northbound', kind: 'above', sign: { ...R1 }, names: 0, rate: 55, lit: 0.5, heads: [{ x: 0, y: 2.56 + (15 + 14 + 6.75) * IN, c: 'R', size: 12, circuit: 0 }] });
const lined = (n = 16, flat = 14.6 * IN) => ({ name: 'Test Street at Trial Avenue', bound: 'northbound', kind: 'edge', sign: { ...R1 }, names: 3.4, rate: 55, lit: 0.5, leds: { at: lights.ring(n, flat), dia: 0.25 * IN, color: 'R', dims: true } });
const lamp = (what, level, rule, change, ctx) => { const q = above(); change(q); expect(what, lights.check(q, ctx), level, rule); };
const rim = (what, level, rule, change, ctx) => { const q = lined(); change(q); expect(what, lights.check(q, ctx), level, rule); };
expect('a good beacon over a STOP sign', lights.check(above()));
expect('sixteen LEDs in the border of one', lights.check(lined()));
expect('forty-eight of them', lights.check(lined(48)));
lamp('a yellow beacon over a STOP sign', 'must', '4S.05', (q) => { q.heads[0].c = 'Y'; });
lamp('a STOP beacon over YIELD', 'must', '4S.05', (q) => { q.sign.code = 'R1-2'; });
lamp('a STOP beacon at a signal', 'must', '4S.05', () => {}, { control: 'signal' });
lamp('one under a flasher over the junction', 'must', '4S.02', () => {}, { overhead: true });
lamp('a beacon that touches the sign', 'must', '4S.01', (q) => { q.heads[0].y -= 15 * IN; });
lamp('a beacon 9 in over the sign', 'should', '4S.05', (q) => { q.heads[0].y -= 5 * IN; });
lamp('a beacon 26 in over the sign', 'should', '4S.05', (q) => { q.heads[0].y += 12 * IN; });
lamp('a beacon right over the street names', 'should', '4S.01', (q) => { q.names = 3.2; });
lamp('a beacon 7 ft up', 'must', '4D.09', (q) => { q.sign.up = 1.3; q.heads[0].y = 1.3 + 35.75 * IN; });
lamp('a beacon with a lens of 10 in', 'must', '4S.01', (q) => { q.heads[0].size = 10; });
lamp('a beacon that flashes 65 times a minute', 'must', '4S.01', (q) => { q.rate = 65; });
lamp('a beacon lit for a third of the time', 'must', '4S.01', (q) => { q.lit = 0.33; });
const pair = (q, dx, dy, circuit) => { const h = q.heads[0]; h.x = -dx / 2; q.heads.push({ ...h, x: dx / 2, y: h.y + dy, circuit }); };
lamp('two beacons side by side in turn', 'must', '4S.05', (q) => pair(q, 0.5, 0, 1));
lamp('two side by side together', null, null, (q) => pair(q, 0.5, 0, 0));
lamp('two one over the other together', 'must', '4S.05', (q) => pair(q, 0, 0.36, 0));
rim('yellow LEDs on a STOP sign', 'must', '2A.12', (q) => { q.leds.color = 'Y'; });
rim('LEDs of half an inch', 'must', '2A.12', (q) => { q.leds.dia = 0.5 * IN; });
rim('LEDs at the corners alone', 'must', '2A.12', (q) => { q.leds.at = lights.ring(8, 14.6 * IN); });
rim('a corner without its LED', 'must', '2A.12', (q) => { q.leds.at.shift(); });
rim('LEDs in the middle of the red', 'must', '2A.12', (q) => { q.leds.at = lights.ring(16, 10 * IN); });
rim('LEDs that stand out past the edge', 'must', '2A.12', (q) => { q.leds.at = lights.ring(16, 15 * IN); });
rim('LEDs that are not evenly spaced', 'must', '2A.12', (q) => { const [a, b] = q.leds.at; q.leds.at[1] = [b[0] + (a[0] - b[0]) * 0.5, b[1] + (a[1] - b[1]) * 0.5]; });
rim('LEDs that chase each other', 'must', '2A.12', (q) => { q.leds.circuits = 2; });
rim('LEDs that wait for a car', 'must', '2A.12', (q) => { q.leds.actuated = true; });
rim('LEDs as bright at night as by day', 'must', '2A.12', (q) => { q.leds.dims = false; });
rim('LEDs that flash 40 times a minute', 'must', '2A.12', (q) => { q.rate = 40; });

// Arms that come all the way from the right, where a pole on the left stands beside the lane.
{
	/** The same street with its far right corner 16 m away, and a pole at the far left that carries the arm of the street across. */
	const ramp = (change = () => {}) => {
		const s = signal(), far = 16;
		s.style = 'galvanized'; s.cabinet = { p: [-14, 0, 14] };
		s.poles[0] = { kind: 'mast', p: [far, 0, -7], arms: [{ dir: [-1, 0], y: 6, len: far - 0.4 + 0.6, phase: 2, street: 'Trial Avenue' }], extras: ['evp'], h: 7.4 };
		s.heads.forEach((h) => { h.u += far - 7; h.h = [0, -1]; });
		s.poles.splice(3, 2);
		s.poles.push({ kind: 'mast', p: [-1.8, 0, -7], arms: [{ dir: [0, 1], y: 6, len: 9, phase: 6, street: 'Test Street' }], extras: [], h: 7.4 });
		s.heads.push(...[5.9, 8.4].map((u) => ({ leg: 1, type: 'ball3', phase: 6, mount: 'arm', pole: 3, arm: 0, u, h: [1, 0] })));
		for (const p of s.poles) p.extras ||= [];
		change(s);
		return s;
	};
	const rule = { level: 'must', rule: 'long arm' }, holds = (what, ok) => expect(what, ok ? [] : [{ ...rule, text: 'no' }]);
	expect('16 m of arm where 5 would do', reach.long(ramp()), 'must', 'long arm');
	const s = ramp(), before = s.heads.map((q) => headAt(s, q)), done = reach.shorten(s), a = s.poles[s.heads[0].pole].arms[s.heads[0].arm];
	holds('it is changed once', done.length === 1 && a.len < 6 && !reach.long(s).length && !check(s).some((f) => f.level === 'must'));
	holds('its heads hang where they did, and run to the right', a.dir[0] === 1 && s.heads.every((q, i) => Math.hypot(...headAt(s, q).map((v, k) => v - before[i][k])) < 0.02));
	holds('the pole it left is gone, and the others are found', s.poles.length === 3 && s.peds.every((q) => s.poles[q.pole].kind === 'pedestal') && s.poles[s.heads[0].pole].arms.length === 2 && s.poles[s.heads[0].pole].extras.includes('evp'));
	const kept = (what, change) => expect(what, reach.long(ramp(change)));
	kept('no room for a third arm', (q) => q.poles[3].arms.push({ dir: [0, -1], y: 6, len: 5, phase: 8, street: 'Test Street' }));
	kept('a pole too near for faces so high', (q) => { q.poles[3].p[2] = 1; });
	kept('an arm of the other street in the way', (q) => q.poles.push({ kind: 'mast', p: [0.5, 0, -16], arms: [{ dir: [0, 1], y: 6, len: 12, phase: 4, street: 'Test Street' }, { dir: [0, -1], y: 6, len: 5, phase: 8, street: 'Test Street' }], extras: [], h: 7.4 }));
	kept('an arm as it should be', (q) => { q.poles[0].p[0] -= 8; q.poles[0].arms[0].len -= 8; q.heads.slice(0, 2).forEach((h) => { h.u -= 8; }); });
	const post = ramp((q) => q.heads.push({ leg: 0, type: 'ball3', phase: 2, mount: 'post', pole: 0, y: 3.7, extra: true, h: [0, -1] }));
	reach.shorten(post);
	holds('a low head keeps its place on a post', post.poles[0].kind === 'post' && !post.poles[0].arms.length && post.poles[0].h === undefined);
	const own = [{ d: [0, 1], cut: 6.3, end: 0, e: { ...street_('Test Street', 1, 30), ends: [{ stop: 11.3, xw: [7, 10], lanes: [{ mv: 'TR' }] }] } }, { d: [1, 0], end: 0, cut: 6.3, e: { ...street_('Trial Avenue', 1, 30), ends: [{ stop: 11.3, lanes: [{ mv: 'TR' }] }] } }], t = ramp((q) => { q.legs = own; q.phases[6] = q.phases[2]; q.approaches.push({ ...q.approaches[0], leg: 1, bound: 'eastbound', heading: [1, 0], stop: [-20, 0, 0], phase: 6, lanes: [{ o: 1.7, mv: 'LTR' }] }); });
	reach.shorten(t);
	names.overhead(t, own);
	const sign = t.poles[t.heads[0].pole].arms[t.heads[0].arm].sign;
	expect('the name on an arm that runs to the right', sign ? names.check([t], [], { over: () => 0 }).filter((f) => f.level === 'must') : [{ ...rule, text: 'no name' }]);
}

console.log(`mutcd ${n} checks, ${bad} failed`);
process.exit(bad ? 1 : 0);
