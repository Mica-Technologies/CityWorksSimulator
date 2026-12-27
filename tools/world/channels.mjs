// Water and dry water as shared shapes of a map: `waters: [{ kind, name, path, ... }]`, each along a line of points.
//   channel  a flood channel lined with concrete, a trickle down the middle and a service road along both rims
//   ditch    a small earth ditch with water in it
//   wash     a dry river of sand, cut into the ground itself
//   harbor   water on the right of `path`, with wharves along the part of it named by `quay: [from, to]` (meters along)
// `half` is half the bed, `depth` how far it lies under the land, `side` how wide each slope is. Streets that cross one do
// so as `how[street name]` or `how['*']` says: 'bridge' (the build's own decks, since the ground falls away), 'culvert' (the ground
// stays up between two headwalls) or, in a wash, 'dip' (the street goes down through the bed). See docs/maps.md.
import { add, mul, dot, right, lerp, clamp, smooth, mix } from './util.mjs';
import { line } from './line.mjs';

const KINDS = {
	channel: { half: 8, depth: 5, side: 7, lane: 4.4, apron: 6 },
	ditch: { half: 0.9, depth: 1.1, side: 1.4, lane: 1.0, apron: 5.5 },
	wash: { half: 12, depth: 1.8, side: 20 },
	harbor: { drop: 2.6, deep: 6, out: 400, deck: 14 },
};
/** The ground under a lining keeps this far inside it: its grid is coarser than the shape. */
const KEEP = 3.5;
/** From the edge of a street's own ground to the headwall of a culvert. */
const WALL = 6.5;
const SAND = [0.6, 0.5, 0.36], DARK = [0.012, 0.012, 0.012], RUBBER = [0.03, 0.03, 0.032], STEEL = [0.13, 0.13, 0.12];
const UPN = [0, 1, 0];

/** `grid`: { HALF, STEP, NG }; `sample(F, x, z)` reads a field; HR is the ground as the streets have it, changed for a harbor and a dip. */
export function planWaters(defs, { grid, sample, HR, net, reach, log }) {
	const { HALF, STEP, NG } = grid, roadY = (p) => sample(HR, p[0], p[1]), list = [];
	/** Every point of the grid within `far` of the line: use(k, p, along, o), `o` to the right of it. */
	const around = (w, far, use) => {
		const xs = w.path.map((p) => p[0]), zs = w.path.map((p) => p[1]), at = (v) => (v + HALF) / STEP;
		const i0 = Math.max(0, Math.floor(at(Math.min(...xs) - far))), i1 = Math.min(NG - 1, Math.ceil(at(Math.max(...xs) + far)));
		const j0 = Math.max(0, Math.floor(at(Math.min(...zs) - far))), j1 = Math.min(NG - 1, Math.ceil(at(Math.max(...zs) + far)));
		for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
			const p = [i * STEP - HALF, j * STEP - HALF], [s, left] = w.L.place(p[0], p[1]);
			if (Math.abs(left) <= far) use(j * NG + i, p, s, -left);
		}
	};
	/** How far a point lies beyond the ends of the line. */
	const beyond = (w, p) => Math.max(dot([p[0] - w.A[0], p[1] - w.A[1]], mul(w.L.way(w.L.a), -1)), dot([p[0] - w.B[0], p[1] - w.B[1]], w.L.way(w.L.b)), 0);

	for (const def of defs) {
		const base = KINDS[def.kind];
		if (!base) throw new Error(`${def.name}: no water of the kind ${def.kind}`);
		const w = { ...base, ...def, L: line({ path: def.path }, HALF), crossings: [] };
		w.A = w.L.at(w.L.a); w.B = w.L.at(w.L.b);
		if (w.kind === 'harbor') {
			w.quay ||= [w.L.a, w.L.b];
			let t = 0, n = 0;
			for (let s = w.L.a; s <= w.L.b; s += 10) { t += roadY(w.L.across(s, 0)); n++; }
			w.y = def.y ?? t / n;
			w.level = w.y - w.drop;
			// The land behind a wharf is as level as the wharf.
			around(w, 140, (k, p, s, o) => { const q = (1 - smooth(60, 130, -o)) * (1 - smooth(5, 70, beyond(w, p))); HR[k] = lerp(HR[k], w.y, q); });
		} else w.top = w.half + w.side;
		list.push(w);
	}
	for (const w of list) {
		if (w.kind === 'harbor') continue;
		// The bed falls all the way, and never lies less than `depth` under the lower bank.
		const N = Math.round((w.L.b - w.L.a) / 10), sea = w.mouth && list.find((q) => q.name === w.mouth), bed = [];
		if (w.mouth && !sea) throw new Error(`${w.name}: no harbor called ${w.mouth}`);
		for (let k = 0; k <= N; k++) {
			const s = w.L.a + k * 10, low = Math.min(...[-w.top, 0, w.top].map((o) => roadY(w.L.across(s, o))));
			bed.push(Math.min(low - w.depth, k ? bed[k - 1] - 0.015 : 1e9));
		}
		if (sea) for (let k = 0; k <= N; k++) bed[k] = Math.min(bed[k], lerp(bed[k], sea.level - 0.7, smooth(N - 25, N - 4, k)));
		w.sea = sea;
		w.bedY = (s) => { const t = clamp((s - w.L.a) / 10, 0, N - 1e-6), i = Math.floor(t); return lerp(bed[i], bed[i + 1], t - i); };
		for (const e of net.edges) {
			if (e.cls === 'ramp') continue;
			const off = (s) => w.L.off(e.path.at(s));
			for (let s = 2; s < e.len; s += 2) {
				if (off(s - 2) < 0 === off(s) < 0) continue;
				let a = s - 2, b = s;
				for (let k = 0; k < 20; k++) { const m = (a + b) / 2; if (off(a) * off(m) <= 0) b = m; else a = m; }
				const p = e.path.at(a);
				// Past the end of the line it only passes by.
				const at = w.L.s(p);
				if (Math.abs(off(a)) > 0.5 || at < 0 || at > w.L.path.length) continue;
				const d = e.path.dir(a), cos = Math.abs(dot(right(d), w.L.way(at))), how = w.how?.[e.name] || w.how?.['*'] || 'bridge';
				if (cos < 0.8) throw new Error(`${e.name} crosses ${w.name} at too sharp an angle`);
				if (!['bridge', 'culvert', 'dip'].includes(how) || (how === 'dip' && w.kind !== 'wash')) throw new Error(`${e.name} cannot cross ${w.name} by a ${how}`);
				if (how === 'culvert' && cos < 0.95) throw new Error(`${e.name}: a culvert has to be square to ${w.name}`);
				const x = { w, e, s: a, p, at, how, d, cos, R: reach(e, a), side: roadY(p) };
				w.crossings.push(x);
				(e.waters ||= []).push(x);
				// Down through the bed and up again, the whole width of the street and its banks.
				if (how === 'dip') around(w, w.top + 8, (k, q, s2, o) => {
					const far = Math.abs(dot([q[0] - p[0], q[1] - p[1]], right(d)));
					if (far < x.R + 30) HR[k] = lerp(HR[k], Math.min(HR[k], lerp(w.bedY(s2) + 0.12, HR[k], smooth(w.half - 2, w.top + 4, Math.abs(o)))), 1 - smooth(x.R + 8, x.R + 30, far));
				});
			}
		}
		w.crossings.sort((a, b) => a.at - b.at);
	}
	log(`water: ${list.map((w) => `${w.name} (${w.kind}, ${Math.round(w.L.b - w.L.a)} m${w.crossings.length ? `, ${w.crossings.map((x) => `${x.e.name} by ${x.how}`).join(', ')}` : ''})`).join('; ')}`);

	/** Cuts them into the ground. Under a culvert it stays up. */
	const carve = (HT) => {
		for (const w of list) {
			if (w.kind === 'harbor') {
				const floor = w.level - w.deep;
				const X = w.path.map((p) => p[0]), Z = w.path.map((p) => p[1]), m = w.out + 40;
				for (let j = 0; j < NG; j++) for (let i = 0; i < NG; i++) {
					const p = [i * STEP - HALF, j * STEP - HALF];
					if (p[0] < Math.min(...X) - m || p[0] > Math.max(...X) + m || p[1] < Math.min(...Z) - m || p[1] > Math.max(...Z) + m) continue;
					const [s, left] = w.L.place(p[0], p[1]), o = -left, end = beyond(w, p), k = j * NG + i, wharf = end === 0 && s >= w.quay[0] - 2 && s <= w.quay[1] + 2;
					if (o < -30 || (end > 0 && dot([p[0] - (s < (w.L.a + w.L.b) / 2 ? w.A : w.B)[0], p[1] - (s < (w.L.a + w.L.b) / 2 ? w.A : w.B)[1]], right(w.L.way(s))) < 0)) continue;
					// Under the deck of a wharf the ground falls away behind its wall; elsewhere there is a bank of a third.
					if (wharf && o <= 0) { if (o > -9) HT[k] = Math.min(HT[k], lerp(w.y - 0.35, floor, smooth(-6.5, -1, o))); continue; }
					const t = Math.max(smooth(0, 26, end), smooth(w.out - 26, w.out, o), wharf ? 0 : 1 - smooth(-14, 12, o));
					HT[k] = Math.min(HT[k], lerp(floor, HT[k], t));
				}
				continue;
			}
			around(w, w.top + 12, (k, p, s, o) => {
				const a = Math.abs(o), bed = w.bedY(s), end = beyond(w, p);
				let y = w.kind === 'wash'
					? lerp(bed, HT[k], smooth(w.half - 2, w.top, a))
					: lerp(bed - 0.3, HT[k], clamp((a - w.half - KEEP) / (w.side + 4.5), 0, 1));
				if (end > 0) y = lerp(y, HT[k], smooth(0, 14, end));
				for (const x of w.crossings) if (x.how === 'culvert') {
					const far = Math.abs(dot([p[0] - x.p[0], p[1] - x.p[1]], right(x.d))) - x.R;
					if (far < WALL) y = lerp(HT[k], y, clamp((far - 1) / (WALL - 2), 0, 1));
				}
				HT[k] = Math.min(HT[k], y);
			});
		}
	};
	/** How near a point is to water: negative inside the shape, its service roads and wharves too. */
	const gap = (p) => list.reduce((m, w) => {
		const [, left] = w.L.place(p[0], p[1]);
		if (w.kind !== 'harbor') return Math.min(m, Math.max(Math.abs(left) - w.top - (w.lane || 0) - 2, beyond(w, p) - 14));
		const o = -left, end = beyond(w, p);
		return Math.min(m, Math.max(-w.deck - 1 - o, o - w.out, end - 26));
	}, 1e9);
	/** Puts them on the phone's map: stroke(p, wide, colour). */
	const paint = (stroke) => {
		for (const w of list) for (let s = w.L.a; s < w.L.b; s += 3) {
			if (w.kind === 'harbor') for (let o = 2; o < w.out; o += 3) stroke(w.L.across(s, o), 5, [92, 128, 158]);
			else stroke(w.L.across(s, 0), Math.max(w.half * 2, 4), w.kind === 'wash' ? [222, 206, 170] : w.kind === 'channel' ? [150, 166, 176] : [92, 128, 158]);
		}
	};

	const draw = ({ chunkAt, solid, landY }) => {
		const flat = (v) => [v[0], v[2]], V = (p, y) => [p[0], y, p[1]];
		/** A face on `mat`, corners clockwise from the front; the square is the one its middle lies in. */
		const face = (mat, k, uv2, n, hard = true, far = false) => {
			const c = chunkAt(mix(flat(k[0]), flat(k[2]), 0.5));
			for (const kit of far ? [c.kit, c.far] : [c.kit]) kit.get(mat).quad(k[0], k[1], k[2], k[3], mat === 'flat' ? null : k.map((v) => (Math.abs(n?.[1] ?? 1) > 0.4 ? flat(v) : [v[0] + v[2], v[1]])), uv2, n);
			if (hard) { solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]); }
		};
		const tint = (k, col, n, rough = 0.95, hard = true) => { const c = chunkAt(mix(flat(k[0]), flat(k[2]), 0.5)); c.kit.get('flat').quad(k[0], k[1], k[2], k[3], Array(4).fill([col[0], col[1]]), [col[2], rough], n); if (hard) { solid(c, k[0], k[1], k[2]); solid(c, k[0], k[2], k[3]); } };
		const block = (m, f, lo, hi, y0, y1, col, rough = 0.9) => {
			// A box with its middle at m, `f` its own z: lo and hi are [x, z].
			const r = right(f), at = (x, z, y) => V(add(add(m, mul(r, x)), mul(f, z)), y), n = (d) => [d[0], 0, d[1]];
			const [a, b] = lo, [c, d] = hi;
			tint([at(a, d, y1), at(c, d, y1), at(c, b, y1), at(a, b, y1)], col, UPN, rough);
			for (const [p, q, d2] of [[[c, d], [a, d], f], [[a, b], [c, b], mul(f, -1)], [[c, b], [c, d], r], [[a, d], [a, b], mul(r, -1)]]) tint([at(...p, y1), at(...q, y1), at(...q, y0), at(...p, y0)], col, n(d2), rough);
		};
		for (const w of list) {
			const at = (s, o, y) => V(w.L.across(s, o), y);
			if (w.kind === 'harbor') {
				for (let s = w.L.a - 20; s < w.L.b + 20; s += 40) for (let o = -12; o < w.out; o += 60) {
					const s1 = Math.min(s + 40, w.L.b + 20), o1 = Math.min(o + 60, w.out);
					const q = (u, v) => { const e = u - clamp(u, w.L.a, w.L.b), c = clamp(u, w.L.a, w.L.b); return V(add(w.L.across(c, v), mul(w.L.way(c), e)), w.level); };
					face('water', [q(s, o), q(s1, o), q(s1, o1), q(s, o1)], [0, 0], UPN, false, true);
				}
				for (let s = Math.ceil(w.quay[0] / 10) * 10; s < w.quay[1] - 0.1; s += 10) {
					const s1 = Math.min(s + 10, w.quay[1]), y = w.y + 0.03, m = w.L.across((s + s1) / 2, 0), f = w.L.way(s), r = right(f), h = (s1 - s) / 2;
					face('concrete', [at(s, -w.deck, y), at(s1, -w.deck, y), at(s1, 0, y), at(s, 0, y)], [0.4, 0], UPN, true, true);
					face('concrete', [at(s, 0, y), at(s1, 0, y), at(s1, 0, w.level - w.deep), at(s, 0, w.level - w.deep)], [0.8, 0], [r[0], 0, r[1]]);
					// A timber to stop a wheel, fenders of rubber down the wall, and every other time a bollard.
					block(add(m, mul(r, -0.3)), f, [-0.16, -h + 0.4], [0.16, h - 0.4], y, y + 0.3, [0.62, 0.5, 0.06]);
					block(add(m, mul(r, 0.22)), f, [-0.22, -0.3], [0.22, 0.3], w.level - 0.6, y - 0.1, RUBBER, 0.95);
					if (Math.round(s / 10) % 2 === 0) { const b = add(w.L.across(s + 2, 0), mul(r, -1.1)); block(b, f, [-0.2, -0.2], [0.2, 0.2], y, y + 0.55, STEEL, 0.5); block(b, f, [-0.32, -0.32], [0.32, 0.32], y + 0.55, y + 0.72, STEEL, 0.5); }
					// Nobody drives over the edge.
					chunkAt(m).boxes.push(m[0] - r[0] * 0.3, y + 0.6, m[1] - r[1] * 0.3, 0.12, 0.6, h, Math.atan2(-f[0], -f[1]));
				}
				for (const s of w.quay) { const f = w.L.way(s), out = s === w.quay[0] ? mul(f, -1) : f, k = [at(s, 0, w.y + 0.03), at(s, -w.deck, w.y + 0.03), at(s, -w.deck, w.level - w.deep), at(s, 0, w.level - w.deep)]; face('concrete', s === w.quay[0] ? [k[1], k[0], k[3], k[2]] : k, [0.8, 0], [out[0], 0, out[1]]); }
				continue;
			}
			if (w.kind === 'wash') {
				// Sand on the very triangles of the ground, a finger above them, cut off along its edge.
				const over = (m) => {
					const [s, left] = w.L.place(m[0], m[1]);
					let a = Math.abs(left) - w.half - (Math.sin(s / 17) + Math.sin(s / 7.3)) * 1.4;
					for (const x of w.crossings) a = Math.max(a, x.R + (x.how === 'culvert' ? WALL - 0.5 : 3.6) - Math.abs(dot([m[0] - x.p[0], m[1] - x.p[1]], right(x.d))));
					return Math.max(a, beyond(w, m) || -1);
				};
				around(w, w.half + STEP * 2, (k, p) => {
					if (p[0] >= HALF || p[1] >= HALF) return;
					const q = [[0, 0], [STEP, 0], [STEP, STEP], [0, STEP]].map(([x, z]) => { const m = [p[0] + x, p[1] + z]; return { m, y: landY(m[0], m[1]) + 0.035, d: over(m) }; });
					const t = 0.95 + 0.1 * Math.abs(Math.sin(k * 12.9898) * 43758.5453 % 1), c = chunkAt([p[0] + STEP / 2, p[1] + STEP / 2]);
					for (const tri of [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]) {
						const out = [];
						tri.forEach((u, n) => {
							const v = tri[(n + 1) % 3];
							if (u.d <= 0) out.push([u.m[0], u.y, u.m[1]]);
							if (u.d <= 0 !== v.d <= 0) { const f = u.d / (u.d - v.d); out.push([lerp(u.m[0], v.m[0], f), lerp(u.y, v.y, f), lerp(u.m[1], v.m[1], f)]); }
						});
						if (out.length < 3) continue;
						const S = c.kit.get('flat'), id = out.map((v) => S.vert(v, UPN, [SAND[0] * t, SAND[1] * t], [SAND[2] * t, 0.98]));
						for (let n = 1; n < id.length - 1; n++) S.tri(id[0], id[n], id[n + 1]);
					}
				});
			}
			// Where a street or its culvert stands in the way: [from, to] along the water.
			const shut = w.crossings.filter((x) => x.how === 'culvert').map((x) => [x.at - (x.R + WALL) / x.cos, x.at + (x.R + WALL) / x.cos]);
			const under = w.crossings.map((x) => { const more = (x.R + 0.7) / x.cos + (w.top + 5) * Math.sqrt(1 - x.cos * x.cos) / x.cos; return [x.at - more, x.at + more]; });
			if (w.kind !== 'wash') {
				const cuts = [...new Set([...Array.from({ length: Math.round((w.L.b - w.L.a) / 10) + 1 }, (_, k) => w.L.a + k * 10), ...[...shut, ...under].flat()])].filter((s) => s >= w.L.a && s <= w.L.b).sort((a, b) => a - b).filter((s, i, l) => i === 0 || s - l[i - 1] > 0.02);
				const mat = w.kind === 'channel' ? 'concrete' : 'grass', wear = [0.75, 0];
				for (let i = 0; i < cuts.length - 1; i++) {
					const a = cuts[i], b = cuts[i + 1], m = (a + b) / 2, inside = (l, x = m) => l.some(([u, v]) => x > u && x < v);
					if (inside(shut)) continue;
					const A = w.bedY(a), B = w.bedY(b), H = w.half, T = w.top, rim = (s, o) => sample(HR, ...w.L.across(s, o));
					face(mat, [at(a, -H, A), at(b, -H, B), at(b, H, B), at(a, H, A)], wear, UPN);
					const wet = w.kind === 'ditch' ? 0.38 : 0.03, sea = w.sea ? w.sea.level : -1e9, deep = Math.max(A + wet, B + wet) < sea;
					const run = (s, bed) => (deep ? H + w.side * clamp((sea - bed) / w.depth, 0, 1) : w.kind === 'ditch' ? H + w.side * wet / w.depth : 1.1), yw = (bed) => (deep ? sea + 0.01 : bed + wet);
					face('water', [at(a, -run(a, A), yw(A)), at(b, -run(b, B), yw(B)), at(b, run(b, B), yw(B)), at(a, run(a, A), yw(A))], [0, 0], UPN, false);
					for (const m2 of [1, -1]) {
						const f = (k, material, n, uv = wear) => face(material, m2 > 0 ? k : [k[1], k[0], k[3], k[2]], uv, n), ra = rim(a, m2 * T), rb = rim(b, m2 * T), r = mul(right(w.L.way(m)), -m2), up = w.side / Math.hypot(w.side, w.depth);
						f([at(a, m2 * H, A), at(b, m2 * H, B), at(b, m2 * T, rb), at(a, m2 * T, ra)], mat, [r[0] * (1 - up), up, r[1] * (1 - up)]);
						if (inside(under)) continue;
						const L = T + w.lane, F = L + w.apron, la = rim(a, m2 * L), lb = rim(b, m2 * L), far = (s) => { const p = w.L.across(s, m2 * F); return landY(p[0], p[1]) - 0.04; };
						f([at(a, m2 * T, ra), at(b, m2 * T, rb), at(b, m2 * L, lb), at(a, m2 * L, la)], w.kind === 'channel' ? 'asphalt' : 'grass', UPN, [w.kind === 'channel' ? 0.95 : 0, 0]);
						f([at(a, m2 * L, la), at(b, m2 * L, lb), at(b, m2 * F, far(b)), at(a, m2 * F, far(a))], 'grass', UPN, [0, 0]);
						// The bank ends at a wall where a street goes over.
						for (const [s2, d, next] of [[a, -1, cuts[i - 1]], [b, 1, cuts[i + 2]]]) {
							if (next !== undefined && !inside(under.concat(shut), (s2 + next) / 2)) continue;
							const top = [at(s2, m2 * T, rim(s2, m2 * T)), at(s2, m2 * L, rim(s2, m2 * L)), at(s2, m2 * F, far(s2))], n = mul(w.L.way(s2), d);
							for (let k = 0; k < 2; k++) { const q = [top[k], top[k + 1], ...[top[k + 1], top[k]].map((v) => [v[0], v[1] - 1.7, v[2]])]; face('concrete', d * m2 > 0 ? [q[1], q[0], q[3], q[2]] : q, [0.8, 0], [n[0], 0, n[1]]); }
						}
					}
				}
			}
			for (const x of w.crossings) {
				if (x.how !== 'culvert') continue;
				const W = w.kind === 'wash' ? w.half + 2 : w.top, n = Math.max(1, Math.floor(w.half * 2 / 3.4)), wide = Math.min(1.45, w.half / n - 0.2);
				for (const m of [1, -1]) {
					const s0 = x.at + m * (x.R + 0.4) / x.cos, s1 = x.at + m * (x.R + WALL) / x.cos, bed = w.bedY(s1), out = mul(w.L.way(s1), m), k = [[s0, -W], [s0, W], [s1, W], [s1, -W]];
					const y0 = sample(HR, ...w.L.across(s0, 0)) - 0.03, y1 = Math.max(y0 - 0.1, bed + 0.9), turn = (q) => (m > 0 ? q : [q[1], q[0], q[3], q[2]]), r = right(w.L.way(s1));
					face('concrete', turn([at(...k[0], y0), at(...k[3], y1), at(...k[2], y1), at(...k[1], y0)]), [0.7, 0], UPN);
					face('concrete', turn([at(...k[2], y1), at(...k[3], y1), at(...k[3], bed - 0.8), at(...k[2], bed - 0.8)]), [0.8, 0], [out[0], 0, out[1]]);
					for (const q of [1, -1]) { const z = [at(s0, q * W, y0), at(s1, q * W, y1), at(s1, q * W, bed - 0.8), at(s0, q * W, bed - 0.8)]; face('concrete', q * m > 0 ? z : [z[1], z[0], z[3], z[2]], [0.8, 0], [r[0] * q, 0, r[1] * q]); }
					const high = Math.min(y1 - bed - 0.35, 2.6), pit = s1 + m * 0.02;
					for (let i = 0; i < n; i++) { const c = (i + 0.5) * 2 * w.half / n - w.half; tint(turn([at(pit, c + wide, bed + high), at(pit, c - wide, bed + high), at(pit, c - wide, bed), at(pit, c + wide, bed)]), DARK, [out[0], 0, out[1]], 1, false); }
				}
			}
		}
	};
	const r2 = (v) => Math.round(v * 100) / 100;
	const data = () => list.map((w) => ({
		kind: w.kind, name: w.name, ...(w.kind === 'harbor' ? { level: r2(w.level), y: r2(w.y), out: w.out, quay: w.quay } : { half: w.half, top: w.top, depth: w.depth }),
		pts: Array.from({ length: Math.floor((w.L.b - w.L.a) / 20) + 1 }, (_, k) => w.L.a + k * 20).flatMap((s) => { const p = w.L.across(s, 0); return [r2(p[0]), r2(w.kind === 'harbor' ? w.y : w.bedY(s)), r2(p[1])]; }),
		crossings: w.crossings.map((x) => ({ e: x.e.id, s: r2(x.s), how: x.how, p: [r2(x.p[0]), r2(roadY(x.p)), r2(x.p[1])] })),
	}));
	/** Every place on the ground they take up, about `step` apart: for the map of what is free. */
	const taken = function* (step) {
		for (const w of list) {
			const more = w.kind === 'harbor' ? 26 : 4, lo = w.kind === 'harbor' ? -w.deck - 1 : -w.top - (w.lane || 0) - 2, hi = w.kind === 'harbor' ? w.out : -lo;
			for (let s = w.L.a - more; s <= w.L.b + more; s += step) { const c = clamp(s, w.L.a, w.L.b); for (let o = lo; o <= hi; o += step) yield add(w.L.across(c, o), mul(w.L.way(c), s - c)); }
		}
	};
	return { list, carve, taken, gap, paint, draw, data };
}
