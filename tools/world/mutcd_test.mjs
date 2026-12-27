// Runs the MUTCD checks on one good intersection and one good street, then breaks each rule on purpose:
//   node tools/world/mutcd_test.mjs
// A broken Standard has to come back as `must`, broken Guidance as `should`, and the good ones as nothing.
// `house` is Guidance that stops the build all the same, and says that it is.
import { check, kinematic, HOUSE } from './mutcd.mjs';
import * as signs from './signs.mjs';
import { packOf } from './rules.mjs';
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
on('two buttons on one pole', 'should', '4I.05', (s) => { s.peds[1].pole = 1; });
on('a button in line with its crosswalk', 'must', '4I.05', (s) => { s.poles[1].p[2] = 8.5; });
on('a pole in front of the ramp', 'should', '4A.07', (s) => { s.poles[1].p[2] = 8.2; });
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

// The signs of streets with a median, on the test district's own streets.
const { buildNetwork } = await import('./network.mjs');
const { default: SW } = await import('./maps/southwest_test.mjs');
const wide = () => {
	const net = buildNetwork({ ...SW.makePlan(SW.seed), bikes: SW.bikes, pack: SW.pack }), taken = [];
	return { net, crossings: [], signs: signs.plan({ net, crossings: [], roadY: () => 0, isBridge: () => false, KERB: 0.15, taken: (p, r) => taken.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < r), keep: (p) => taken.push(p) }) };
};
const median = (what, level, rule, change) => { const t = wide(); change(t); expect(what, signs.check(t).filter((f) => /^2[ABC]/.test(f.rule)), level, rule); };
const first = (t, test) => { const q = t.signs.find(test); if (!q) throw new Error('the test district has no such sign'); return q; };
const without = (t, test) => { t.signs.splice(t.signs.indexOf(first(t, test)), 1); };
expect('good streets with a median', signs.check(wide()).filter((f) => f.level === 'must'));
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

console.log(`mutcd ${n} checks, ${bad} failed`);
process.exit(bad ? 1 : 0);
