// The styles of maps, without building one: every style has every piece the build asks for, and nothing of one region is
// put up in another. Then the small dry town, if it is there: what stands in it is its own style's.
//   node tools/world/styles_test.mjs [folder of a built map ...]
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { STYLES, PIECES, FIRST, styleOf, strays } from './styles.mjs';
import { prefabs } from './prefabs.mjs';

let bad = 0, good = 0;
const ok = (yes, what) => { if (yes) good++; else { bad++; console.log(`  NOT SO: ${what}`); } };
const throws = (f) => { try { f(); return false; } catch { return true; } };

const src = fs.readFileSync(path.join(import.meta.dirname, 'build.mjs'), 'utf8');
for (const [, piece] of src.matchAll(/\bLOOK\.(\w+)/g)) ok(piece === 'id' || piece in PIECES, `build.mjs asks a style for ${piece}, which styles.mjs does not list`);
ok(throws(() => styleOf('atlantis')) && throws(() => styleOf(FIRST).nothing), 'a style or a piece that is not there is an error');
ok(styleOf(undefined).id === FIRST, 'a map that names no style looks as the first one');

const named = (own) => [...new Set([...Object.values(own.trees).flat(), ...Object.keys(own.homes), ...Object.keys(own.tones)])];
const sizes = {};
for (const [name, own] of Object.entries(STYLES)) {
	ok(own.id === name, `${name} calls itself ${own.id}`);
	for (const p of Object.keys(PIECES)) ok(p in own, `${name} says nothing about ${p}`);
	for (const p of Object.keys(own)) ok(p === 'id' || p in PIECES, `${name} has ${p}, which nobody asks for`);
	const have = prefabs(own.prefabs);
	for (const k of named(own)) ok(k in have, `${name} plants or builds ${k} and has no such model`);
	for (const [other, o] of Object.entries(STYLES)) if (other !== name) {
		// A model of the same name has to be a style's own work. One that it lacks would stop the build.
		const only = Object.keys(o.prefabs).filter((k) => !(k in own.prefabs) && !(k in have));
		ok(only.length > 0 && strays(own, new Set(only), new Set(), new Set(Object.keys(have))).length === only.length, `${other}'s models would pass on a map of ${name}`);
		ok(!named(own).some((k) => k in o.prefabs && !(k in own.prefabs)), `${name} leans on models of ${other}`);
		ok(!own.facades.some((k) => o.facades.includes(k)), `${name} and ${other} share walls`);
		ok(!own.shops.some((s) => o.shops.includes(s)) && !own.big.some((s) => o.big.includes(s)), `${name} and ${other} share names of shops`);
	}
	ok(strays(own, new Set(), new Set([99]), new Set()).length === 1, `${name}: a wall of no style passes`);
	// Every triangle's front is on the side its normal says, and nothing is without a size.
	let turned = 0, broken = 0, under = 0;
	for (const [k, s] of Object.entries(own.prefabs)) {
		void s;
		let n = 0;
		for (const [mat, S] of Object.entries(have[k])) for (let i = 0; i < S.i.length; i += 3) {
			n++;
			const [a, b, c] = [0, 1, 2].map((q) => S.v.slice(S.i[i + q] * 10, S.i[i + q] * 10 + 10));
			if ([...a, ...b, ...c].some((v) => !Number.isFinite(v))) { broken++; continue; }
			// A face made from its corners alone agrees with itself however it lies: roof tiles are known to look up.
			if (mat === 'flat' && a[9] > 4 && a[9] < 5 && a[4] < -0.01) under++;
			if (mat === 'leaf') continue;                                // drawn from both sides
			const e = [0, 1, 2].map((q) => b[q] - a[q]), f = [0, 1, 2].map((q) => c[q] - a[q]), g = [f[1] * e[2] - f[2] * e[1], f[2] * e[0] - f[0] * e[2], f[0] * e[1] - f[1] * e[0]], l = Math.hypot(...g);
			if (l > 1e-7 && g[0] * (a[3] + b[3] + c[3]) + g[1] * (a[4] + b[4] + c[4]) + g[2] * (a[5] + b[5] + c[5]) < -0.05 * l) turned++;
		}
		sizes[`${name} ${k}`] = n;
		ok(n > 0 && n <= 2600, `${name}: ${k} has ${n} triangles`);
	}
	ok(broken === 0, `${name}: ${broken} triangles are not made of numbers`);
	ok(under === 0, `${name}: ${under} pieces of tiled roof look down`);
	// The gables of the first map's houses are lit from their own hand-set normals.
	if (name !== FIRST) ok(turned === 0, `${name}: ${turned} triangles show their back`);
}

for (const dir of process.argv.slice(2)) {
	const map = JSON.parse(fs.readFileSync(path.join(dir, 'map.json'), 'utf8')), own = styleOf(map.style), have = new Set(Object.keys(prefabs(own.prefabs, map))), found = {}, walls = new Set();
	for (const file of fs.readdirSync(path.join(dir, 'chunks'))) {
		const b = fs.readFileSync(path.join(dir, 'chunks', file)), r = zlib.inflateSync(b.subarray(4)), l = r.readUInt32LE(0), h = JSON.parse(r.subarray(8, 8 + l).toString());
		for (const i of h.instances) found[i.name] = (found[i.name] || 0) + i.n;
		for (const s of h.surfaces) if (s.mat === 'facade') for (let i = 0; i < s.n; i++) walls.add(Math.floor(r.readFloatLE(8 + l + s.at[3] + i * 8) + 0.001));
	}
	for (const k of Object.keys(found)) ok(have.has(k) || k.startsWith('car_'), `${dir}: ${k} stands there and is not of ${own.id}`);
	for (const k of walls) ok(own.facades.includes(k), `${dir}: a wall of style ${k}`);
	// What the style has is also used: a piece that never finds room is as good as missing.
	if (path.basename(dir) === 'testlook') {
		const unused = Object.keys(own.prefabs).filter((k) => !found[k] && !k.endsWith('~far') && !['shelter', 'crane_quay'].includes(k));
		ok(unused.length === 0, `never put up: ${unused.join(', ')}`);
		ok(own.facades.every((k) => walls.has(k)), `walls never built: ${own.facades.filter((k) => !walls.has(k)).join(', ')}`);
	}
	console.log(`${path.basename(dir)}: ${own.id}, ${Object.keys(found).length} kinds of things, walls ${[...walls].sort((a, b) => a - b).join(' ')}`);
}
console.log(`styles: ${good} right, ${bad} wrong; largest model ${Object.entries(sizes).sort((a, b) => b[1] - a[1]).slice(0, 4).map(([k, n]) => `${k} ${n}`).join(', ')}`);
process.exit(bad ? 1 : 0);
