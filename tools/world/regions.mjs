// The lines that are only needed near somebody, out of world.json and into regions.bin: how each lane and each way
// across a junction runs, the sidewalks people come along to a crosswalk, and the lines riders follow. world.json is
// read whole when the game opens, and these are most of it. A region is a kilometer square; the game's side is
// game/scripts/world/streets.gd.
import zlib from 'node:zlib';
import fs from 'node:fs';
import path from 'node:path';

const SIZE = 1000;

/** A street is in the region its first end is in, and so are its lanes, their ways on and its bicycle lines. */
function sort(world) {
	const by = new Map(), at = (p) => {
		const k = `${Math.floor((p[0] + world.half) / SIZE)}_${Math.floor((p[2] + world.half) / SIZE)}`;
		if (!by.has(k)) by.set(k, { lanes: [], on: [], bikes: [], roads: [] });
		return by.get(k);
	};
	world.lanes.forEach((l, id) => at(world.nodes[world.edges[l.e].a].p).lanes.push([id, l]));
	world.signals.forEach((s, id) => { if (s.crosswalks.length) at(s.p).on.push([id, s]); });
	world.edges.forEach((e, id) => { if (e.bike) at(world.nodes[e.a].p).bikes.push([id, e]); });
	world.nodes.forEach((n, id) => { if (n.road) at(n.p).roads.push([id, n]); });
	return by;
}

/** Writes them, and takes them out of `world`, which goes to world.json afterwards. */
export function writeRegions(dir, world) {
	const at = {}, files = [];
	let off = 0;
	for (const [key, q] of sort(world)) {
		const parts = [], put = (list) => { const f = Float32Array.from(list, (v) => v + 0);   // no minus nought
			parts.push(Buffer.from(f.buffer)); return list.length / 3; };
		const head = {
			// Of each lane its number, then how many points it has and each way on from it.
			lanes: q.lanes.map(([id, l]) => [id, put(l.p), ...l.next.map((w) => put(w.p))]),
			bikes: q.bikes.map(([id, e]) => [id, ...e.bike.t.map(put)]),
			// The pavement of a junction: its middle, and then its edge all the way round.
			roads: q.roads.map(([id, n]) => [id, put(n.road)]),
			on: q.on.map(([id, s]) => [id, s.crosswalks.map((c) => c.on)]),
		};
		let json = Buffer.from(JSON.stringify(head));
		json = Buffer.concat([json, Buffer.alloc((4 - (json.length % 4)) % 4, 32)]);
		const lead = Buffer.alloc(8);
		lead.writeUInt32LE(json.length, 0);
		const raw = Buffer.concat([lead, json, ...parts]);
		raw.writeUInt32LE(raw.length, 4);
		const z = zlib.deflateSync(raw, { level: 6 }), size = Buffer.alloc(4);
		size.writeUInt32LE(raw.length, 0);
		at[key] = [off, z.length + 4];
		off += z.length + 4;
		files.push(size, z);
	}
	fs.writeFileSync(path.join(dir, 'regions.bin'), Buffer.concat(files));
	for (const l of world.lanes) {
		// How far the street climbs is asked of the whole city at once.
		if (!l.turn) world.edges[l.e].rise = Math.abs(l.p[1] - l.p[l.p.length - 2]);
		delete l.p;
		for (const w of l.next) delete w.p;
	}
	for (const e of world.edges) if (e.bike) delete e.bike.t;
	for (const n of world.nodes) delete n.road;
	for (const s of world.signals) for (const c of s.crosswalks) delete c.on;
	world.regions = { size: SIZE, at };
	return off;
}

/** world.json with the lines put back, for the tools that want the whole city at once. */
export function readWorld(dir) {
	const world = JSON.parse(fs.readFileSync(path.join(dir, 'world.json')));
	if (!world.regions) return world;
	const all = fs.readFileSync(path.join(dir, 'regions.bin'));
	for (const [off, bytes] of Object.values(world.regions.at)) {
		const raw = zlib.inflateSync(all.subarray(off + 4, off + bytes)), n = raw.readUInt32LE(0), head = JSON.parse(raw.subarray(8, 8 + n));
		let at = 8 + n;
		// They were rounded to the centimeter before they were packed.
		const take = (points) => Array.from({ length: points * 3 }, () => { const v = Math.round(raw.readFloatLE(at) * 100) / 100; at += 4; return v; });
		for (const [id, p, ...ways] of head.lanes) { const l = world.lanes[id]; l.p = take(p); ways.forEach((m, i) => { l.next[i].p = take(m); }); }
		for (const [id, ...both] of head.bikes) world.edges[id].bike.t = both.map(take);
		for (const [id, n] of head.roads || []) world.nodes[id].road = take(n);
		for (const [id, on] of head.on) on.forEach((q, i) => { world.signals[id].crosswalks[i].on = q; });
	}
	return world;
}
