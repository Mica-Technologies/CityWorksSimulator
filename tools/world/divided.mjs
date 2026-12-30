// The signs of a divided street: what tells those who cross it, or turn into it, on which side of the median to go,
// and what they may not do where it has no opening. Part of signs.mjs; `must` stops the build there. A street without
// a median gets none of this.
import { add, mul, norm, right, dot } from './util.mjs';
import { nose, across } from './medians.mjs';

const FT = 0.3048, IN = 0.0254;

const divided = (l) => !!l.e.sec.median;
const spanAt = (l, d) => { const s = l.end === 0 ? d : l.e.len - d, [a, b] = across(l.e, s); return { s, wide: b - a, mid: (a + b) / 2 }; };
/** The median runs on through a junction without an opening. */
const through = (n) => n.opening === 'closed';
/** Each approach that has a divided street across its way: `near` is the leg to its right, `far` the one to its left. */
const crossers = (n) => n.legs.filter((l) => l.in && l.e.cls !== 'alley').map((l) => {
	const rgt = right(mul(l.d, -1)), pick = (m) => n.legs.find((q) => q !== l && divided(q) && dot(q.d, rgt) * m > 0.7);
	return { l, near: pick(1), far: pick(-1) };
}).filter((c) => c.near || c.far);
const lanes = (l) => Math.max(l.e.sec.n, (l.e.ends[l.end].lanes || []).length);
/** The side of leg `m`'s street, along its path, that looks towards `d`. */
const sideTo = (m, d) => (dot(right(m.e.path.dir(m.end === 0 ? 0 : m.e.len)), d) > 0 ? 1 : -1);
const corner = (m) => { const E = m.e.ends[m.end]; return (E.xw ? E.xw[1] : m.cut) + 0.7; };

/** Which sign says to keep right at the end of a median this wide: none where it would hang over the curb (2B.39). */
export const keepRight = (wide) => (wide >= 4 * FT ? 'R4-7' : wide >= 18 * IN + 2 * FT ? 'R4-7c' : null);

/** Whether every end of the median that this approach crosses has its Keep Right sign. */
const kept = (c, signs) => [c.near, c.far].every((m) => !m || signs.some((q) => q.nose === m && q.code.startsWith('R4-7')));

export function planDivided({ net, SIGNS, signs, roadY, taken, keep, beside, KERB }) {
	/** A post in the median of leg `l`, about `d` from the node, with these plates on it from the lowest up. */
	const inside = (l, d, f, plates, more) => {
		for (const t of [0, 0.6, 1.2, 1.8, 2.4, 3, 3.6]) {
			const { s, wide, mid } = spanAt(l, d + t), p = add(l.e.path.at(s), mul(right(l.e.path.dir(s)), mid));
			if (taken(p, 0.7)) continue;
			keep(p);
			let low = 0;
			plates.forEach(([code, dir], i) => {
				const z = SIGNS[code], up = low ? low + 0.02 + z.h / 2 : z.up;
				if (!code.startsWith('OM')) low = up + z.h / 2;
				signs.push({ code, dir, e: l.e, s, side: 0, p, f, y: roadY(p) + KERB, up, w: z.w, h: z.h, median: wide, text: '', ...more, post: i === 0 });
			});
			return;
		}
	};
	for (const n of net.nodes) {
		if (n.ctl === 'gate' || !n.legs.some(divided)) continue;
		// Keep to the right of it, and what the end of it looks like in the dark (2B.39, 2C.71).
		if (!through(n) && !(n.ctl === 'free' && n.legs.filter(divided).length > 1)) for (const l of n.legs) {
			if (!divided(l)) continue;
			const d = nose(l.e, l.end) + 0.5, code = keepRight(spanAt(l, d).wide);
			if (!code) continue;
			// Turned a little towards those who come out of the street on that side, where there is one.
			const left = mul(right(l.d), -1), street = n.legs.some((q) => q !== l && q.in && dot(q.d, left) > 0.7);
			inside(l, d, norm(add(mul(l.d, -1), mul(left, street ? 0.27 : 0))), [['OM3-L'], [code]], { nose: l, node: n });
		}
		for (const c of crossers(n)) {
			const big = lanes(c.l) > 1, one = big ? 'R6-1 48' : 'R6-1', turn = big ? ' 36' : '', major = n.opening && n.majorLegs.includes(n.legs.indexOf(c.l));
			const f = c.l.d, more = { node: n, toward: c.l }, ahead = n.legs.some((q) => q !== c.l && q.out && dot(q.d, f) < -0.7);
			const post = (m, side, dir, where) => { const s = corner(m); beside(one, m.e, m.end === 0 ? s : m.e.len - s, side, m.end === 0 ? 1 : -1, { ...more, f, dir, corner: where, close: true, or: where === 'near' ? own : null }); };
			// Where a house stands out to the corner, that by the street they come along: at the back of its sidewalk, clear of a STOP sign.
			const own = () => { const { e, end } = c.l, s = (e.ends[end].xw ? e.ends[end].xw[1] : c.l.cut) + 0.45, side = sideTo(c.l, right(mul(f, -1))); return beside(one, e, end === 0 ? s : e.len - s, side, end === 0 ? 1 : -1, { ...more, f, dir: 1, corner: 'near', close: true, sure: true, off: 0.15 + e.sec.verge + e.sec.walk - SIGNS[one].w / 2 - 0.1 }); };
			if (through(n)) {
				if (major || !c.near) continue;
				// To them it is a one-way street across the end of theirs (2B.49, 11).
				post(c.near, sideTo(c.near, f), 1, 'near');
				inside(c.near, c.near.cut + 0.8, f, [[one, 1], ['R3-2' + turn]], { ...more, corner: 'far' });
				if (ahead) inside(c.near, c.near.cut + 2.4, f, [['R3-27' + turn]], more);
				continue;
			}
			if (n.opening && !major && c.far) {
				const d = nose(c.far.e, c.far.end);
				inside(c.far, d + 1.6, f, [['R3-2' + turn]], more);
				if (ahead) inside(c.far, d + 3.2, f, [['R3-27' + turn]], more);
			}
			// Where a median is too narrow for a sign, one-way signs on the two corners say it instead.
			if (kept(c, signs)) continue;
			if (c.near) post(c.near, sideTo(c.near, f), 1, 'near');
			if (c.far) post(c.far, -sideTo(c.far, f), -1, 'far');
		}
	}
}

export function checkDivided({ net, signs }) {
	const out = [], say = (rule, where, text) => out.push({ level: 'must', rule, text: `${where}: ${text}` });
	for (const n of net.nodes) {
		if (n.ctl === 'gate' || !n.legs.some(divided)) continue;
		const here = signs.filter((q) => q.node === n), at = [...new Set(n.legs.map((l) => l.e.name))].slice(0, 2).join(' at ');
		for (const q of here) if (q.nose) {
			const l = q.nose, d = (l.end === 0 ? q.s : l.e.len - q.s) - nose(l.e, l.end);
			if (d < 0 || d > 5) say('2B.39', at, `${q.code} stands ${(d / FT).toFixed(0)} ft from the end of the median`);
			if (dot(q.f, l.d) > -0.7) say('2B.39', at, `${q.code} cannot be seen from the junction`);
			if (q.code === 'R4-7c' && q.median >= 4 * FT) say('2B.39', at, 'a narrow Keep Right sign on a median of 4 ft or more');
			if (q.code.startsWith('R4-7') && q.w < (q.code === 'R4-7c' ? 18 : 24) * IN - 1e-6) say('2B.03', at, 'Keep Right sign too small');
			if (q.code.startsWith('OM') && (q.w < 12 * IN - 1e-6 || q.h < 36 * IN - 1e-6)) say('2C.70', at, 'object marker under 12 by 36 in');
		}
		for (const c of crossers(n)) {
			const major = n.opening && n.majorLegs.includes(n.legs.indexOf(c.l)), closed = through(n);
			if (closed && (major || !c.near)) continue;
			const mine = here.filter((q) => q.toward === c.l && dot(q.f, c.l.d) > 0.7), many = lanes(c.l) > 1, ways = mine.filter((q) => q.code.startsWith('R6-1'));
			const both = (!c.near || ways.some((q) => q.corner === 'near' && q.dir === 1)) && (!(closed || c.far) || ways.some((q) => q.corner === 'far' && q.dir === (closed ? 1 : -1)));
			if (!both && (closed || !kept(c, here))) say('2B.49', at, `nothing tells ${c.l.e.name} which way the divided street goes`);
			if (ways.some((q) => q.w < (many ? 48 : 36) * IN - 1e-6)) say('2B.03', at, 'ONE WAY sign too small');
			if (!n.opening || major) continue;
			const ahead = n.legs.some((q) => q !== c.l && q.out && dot(q.d, c.l.d) < -0.7), has = (code) => mine.some((q) => q.code === code || q.code === `${code} 36`);
			if (!has('R3-2') && !(closed && both)) say('2B.26', at, `no sign against turning left out of ${c.l.e.name}`);
			if (ahead && !has('R3-27')) say('2B.26', at, `no sign against going straight on from ${c.l.e.name}`);
			if (mine.some((q) => q.code.startsWith('R3-') && q.w < (many ? 36 : 24) * IN - 1e-6)) say('2B.03', at, 'turn prohibition too small for its approach');
		}
	}
	return out;
}
