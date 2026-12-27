// The line of a street that the game gets, and the check that nothing solid stands inside a kerb line, on a made-up bend.
//   node tools/world/kerbs_test.mjs
import { Path, dist, sub, cross, right } from './util.mjs';
import { pavement, solidKind } from './kerbs.mjs';

let bad = 0, n = 0;
const ok = (c, what) => { n++; if (!c) { bad++; console.log('FAIL', what); } };
const away = (p, line) => Math.min(...line.slice(1).map((b, i) => { const a = line[i], d = sub(b, a), l = dist(a, b), t = ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / l; return t < 0 ? dist(p, a) : t > l ? dist(p, b) : Math.abs(cross(sub(p, a), d)) / l; }));

const turn = Array.from({ length: 25 }, (_, i) => { const a = i / 24 * Math.PI / 2; return [Math.sin(a) * 40, -40 + Math.cos(a) * 40]; });
const bend = new Path([[-60, 0], ...turn, [40, -100]]), line = bend.trace(30, 0.05);
const off = (l) => Math.max(...bend.stations(0, bend.length, 0.5).map((s) => away(bend.at(s), l)));
ok(off(bend.stations(0, bend.length, 30).map((s) => bend.at(s))) > 1, 'a point every 30 metres cuts the bend by more than a metre');
ok(off(line) < 0.06, `with more of them where it bends it keeps to the street: ${off(line).toFixed(2)} m off`);
ok(bend.stations(0, bend.length, 30).every((s) => line.some((p) => dist(p, bend.at(s)) < 1e-6)), 'and the old points are all there');
ok(new Path([[0, 0], [30, 0], [90, 0]]).trace(30, 0.05).length === 4, 'a straight street gets no more points');

const st = bend.stations(0, bend.length, 6.5).map((s) => ({ s, p: bend.at(s), r: right(bend.dir(s)), hr: 4, hl: 4 }));
const on = pavement({ edges: [{ name: 'Bend Street', st }], nodes: [] }, [[[-50, -1], [-40, -1], [-40, 1], [-50, 1]]]);
for (const s of [10, 60, 90, 120, 150]) for (const side of [-1, 1]) {
	ok(on(bend.offset(s, side * 4.8)).in === 0, `${s} m along, a pole beside the kerb is fine`);
	ok(on(bend.offset(s, side * 2.5)).in > 0.8, `${s} m along, one in the street is found`);
}
ok(on([-45, 0]).in === 0 && on([-35, 0]).in > 3, 'on an island in the middle it may stand, and beyond that not');
ok(on(bend.offset(90, 2)).street === 'Bend Street', 'it says which street');
ok(solidKind('tree_oak') && solidKind('mailbox') && !solidKind('car_van') && !solidKind('manhole'), 'a tree counts, a parked car and a lid do not');
console.log(`kerbs: ${n} checks, ${bad} bad`);
process.exit(bad ? 1 : 0);
