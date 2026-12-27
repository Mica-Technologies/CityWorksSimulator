// Pressure zones on a made-up row of streets over two hills with a valley between them: the tank on one hill feeds the
// valley through reducing valves, and the other hill is out of its reach, so it gets pumps.
//   node tools/world/wzones_test.mjs
import { Path } from './util.mjs';
import { sortZones, joinZones } from './wzones.mjs';

let bad = 0, n = 0;
const ok = (c, what) => { n++; if (!c) { bad++; console.log('FAIL', what); } };

function town(room = () => true, gap = -1) {
	const nodes = [], edges = [], pipes = [], put = [], said = [], height = [90, 90, 90, 60, 60, 60, 90, 90, 90];
	// Two rows of nine corners, 200 m apart.
	for (let j = 0; j < 2; j++) for (let i = 0; i < 10; i++) nodes.push({ p: [i * 200, j * 200], legs: [] });
	// `gap`: the row of blocks that has no mains, as out in the country.
	const lay = (a, b, h) => { if (a % 10 === gap && b % 10 === gap + 1) return; const id = edges.length, path = new Path([nodes[a].p, nodes[b].p]); edges.push({ id, a, b, path, len: path.length, ends: [{ cut: 8 }, { cut: 8 }], h }); pipes.push({ e: id, a, b, d: 8 }); };
	for (let j = 0; j < 2; j++) for (let i = 0; i < 9; i++) lay(j * 10 + i, j * 10 + i + 1, height[i]);
	for (let i = 0; i < 10; i++) lay(i, 10 + i, height[Math.min(i, 8)]);
	const net = { nodes, edges }, MAP = { water: { zones: [{ name: 'Valley', upTo: 70 }, { name: 'Hills' }] } };
	const sorted = sortZones(MAP, net, pipes, (e) => e.h), walls = [];
	const stations = joinZones({ net, pipes, sorted, from: pipes[0].c, put: (name) => put.push(name), solid: (...a) => walls.push(a), log: (l) => said.push(l), spot: (e, s, side) => room(e) ? { p: [e.path.at(s)[0], e.path.at(s)[1] + side * 8], y: e.h, f: [0, -side] } : null });
	return { net, pipes, sorted, stations, put, walls, said };
}

const t = town(), kinds = t.stations.map((s) => s.k);
ok(t.sorted.patches.filter((p) => p.length).length === 3, 'two hills and a valley are three patches');
ok(kinds.filter((k) => k === 'prv').length === 2, `the valley is fed by two reducing stations: ${kinds}`);
ok(kinds.filter((k) => k === 'pump').length === 1, `the other hill by one pump station: ${kinds}`);
const pump = t.stations.find((s) => s.k === 'pump');
ok(pump && t.pipes[pump.a].z === 0 && t.pipes[pump.b].z === 1, 'which takes water from the valley and gives it to the hill');
ok(pump && [t.pipes[pump.a], t.pipes[pump.b]].every((p) => p.a === pump.n || p.b === pump.n), 'at a corner that both mains reach');
ok(t.put.filter((n) => n === 'pump_station').length === 1 && t.put.filter((n) => n === 'prv_vault').length === 2 && t.walls.length === 1, 'and it stands there, with walls');
// Where nothing can be built, nobody is left without water.
const none = town(() => false);
ok(!none.stations.length && new Set(none.pipes.map((p) => p.c)).size === 1, 'with no room for any station it is all one zone');
const half = town((e) => e.h === 60);
ok(new Set(half.pipes.map((p) => p.c)).size === half.stations.reduce((s, q) => s.add(half.pipes[q.b].c), new Set([half.pipes[0].c])).size, 'and every patch that is left has a way in');
ok(!t.said.some((l) => l.includes('WARNING')), 'a town in one piece is built without a warning');
const cut = town(() => true, 2);
ok(!cut.stations.some((s) => s.k === 'prv') && cut.said.some((l) => l.includes('WARNING') && l.includes('cut off')), 'a town that no main joins to the tank is told of');
console.log(`wzones: ${n} checks, ${bad} bad`);
process.exit(bad ? 1 : 0);
