// Whether the check that all ways are free finds what is in the way and nothing else, whether mailboxes find a place, and
// whether what stands a little wrong is put right: on a made-up street with a driveway, a crosswalk and a freeway beside it.
//   node tools/world/clearway_test.mjs
import { Path, right, sub, dist } from './util.mjs';
import { pavement } from './kerbs.mjs';
import { clearway, block, settle, ROOM } from './clearway.mjs';
import { placeMailboxes } from './mailboxes.mjs';

let bad = 0, n = 0;
const ok = (c, what) => { n++; if (!c) { bad++; console.log('FAIL', what); } };

const path = new Path([[0, 0], [200, 0]]), KERB = 0.15, half = 4;
const st = path.stations(0, 200, 10).map((s) => ({ s, p: path.at(s), r: right(path.dir(s)), hr: half, hl: half, yr: 0, yl: 0, yc: 0 }));
const e = { id: 0, name: 'Plain Street', a: 0, b: 1, cls: 'local', district: 'suburb', len: 200, path, st, sec: { verge: 1.5, walk: 1.5 }, ends: [{ cut: 5, xw: [6, 9], stop: 10 }, { cut: 5, xw: null, stop: 8 }], drives: [{ s: 100, side: 1, hw: 2 }] };
const net = { edges: [e], nodes: [{ p: [0, 0] }, { p: [200, 0] }] };
const fwy = { a: -100, b: 300, half: 19, y: () => -7, name: 'the freeway', at: (s, o = 0) => [s, 100 + o], place: (x, z) => [x, z - 100] };
const free = clearway({ net, paved: pavement(net, []), fwy, KERB });
/** A post `s` along the street and `o` behind the kerb on its right side. */
const post = (s, o, y = 0, r = 0.1, top = 3) => block('post', path.offset(s, half + o), [1, 0], r, r, y, y + top);
const kinds = (...t) => free.look(t).filter((q) => !q.tight).map((q) => q.kind).join();

ok(kinds(post(50, 0.6)) === '', 'a post in the strip of grass is fine');
ok(kinds(post(50, -1)) === 'street', 'one in the street is found');
ok(kinds(post(50, -1, 5)) === '', 'one that begins 5 m over the street is a bridge');
ok(kinds(post(50, -1, 3)) === 'street', 'one that begins 3 m over it is too low');
ok(kinds(post(100, 0.6)) === 'driveway', 'one in a driveway is found');
ok(kinds(post(7.5, 0.3)) === 'crosswalk', 'one in a crosswalk is found');
ok(kinds(block('booth', path.offset(50, half + 2.4), [1, 0], 0.7, 0.7, 0, 3)) === 'sidewalk', 'a booth that fills the sidewalk is found');
ok(kinds(post(50, 1.6)) === '' && free.look([post(50, 2.0, 0, 0.1)]).every((q) => q.tight), 'a thin pole at the edge of the sidewalk leaves enough');
const on = (o, y = -7) => block('pier', [50, 100 + o], [1, 0], 0.4, 0.4, y, y + 6);
ok(kinds(on(0)) === '', 'a pier in the median of the freeway is fine');
ok(kinds(on(8)) === 'freeway' && kinds(on(-17)) === 'freeway', 'one between its lanes or on its shoulder is found');
ok(kinds(on(21)) === '', 'one beyond the shoulder is fine');
ok(kinds(on(8, 0)) === '', 'and what stands on a bridge over it is not in its way');

const ask = (s, from, to, things = []) => placeMailboxes({ net, want: [{ e, side: 1, s, from, to, p: path.offset(s, half), y: () => 0 }], things, size: [0.1, 0.3, 0.24], width: () => half, free, KERB, no: () => false });
const box = (q) => ({ s: q.p[0], o: Math.abs(q.p[1]) - half });
let got = ask(50, 40, 60);
ok(got.list.length === 1 && Math.abs(box(got.list[0]).s - 50) < 0.01, 'a mailbox goes where it was asked for');
ok(box(got.list[0]).o > 0.3 && box(got.list[0]).o < 0.9, 'just behind the kerb');
const f = got.list[0].f, to = sub(path.at(50), got.list[0].p);
ok(f[0] * to[0] + f[1] * to[1] > 0.99 * dist(path.at(50), got.list[0].p), 'with its door to the street');
got = ask(100, 90, 110);
ok(got.list.length === 1 && Math.abs(box(got.list[0]).s - 100) > 2.5, 'beside a driveway, not in it');
got = ask(50, 40, 60, [post(50, 0.6)]);
ok(got.list.length === 1 && Math.abs(box(got.list[0]).s - 50) >= 0.7, 'and beside a post');
got = ask(100, 99, 101);
ok(got.list.length === 0 && got.none === 1, 'one with no place at all is left out');

const tree = post(50, -0.05, 0, 0.1), stuck = post(80, -2);
tree.move = (d) => { tree.went = d; }; tree.drop = () => { tree.gone = true; };
stuck.move = () => {}; stuck.drop = () => { stuck.gone = true; };
const done = settle([tree, stuck], free);
ok(done.moved.length === 1 && Math.hypot(...tree.went) < 0.35 && kinds(tree) === '', 'a tree on the kerb is put a little back');
ok(done.dropped.length === 1 && stuck.gone, 'one in the middle of the street is left out');
ok(ROOM.over > 4.3, 'a truck fits under what is high enough');
console.log(`clearway: ${n} checks, ${bad} bad`);
process.exit(bad ? 1 : 0);
