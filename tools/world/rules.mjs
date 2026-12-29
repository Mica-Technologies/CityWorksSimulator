// Rule packs: what a region's own manual adds to the federal one (MUTCD, 11th Edition). A map names its pack in
// `pack`. The federal checks and this project's house rules are in mutcd.mjs and signs.mjs and always run: a pack only
// ever adds to them, and says which way things are timed where the manual leaves a choice. Merrimack's is `ma`.
//
// Of a pack only what has been read in its text is checked. What was found in a draft, or somewhere else, waits in
// `unread` and is checked by nothing.
const FT = 0.3048;

/** Feet a second at which people are taken to walk where nothing slower is asked for (4I.06). */
export const WALK = 3.5;

export const PACKS = {
	ma: {
		name: 'Federal and Massachusetts',
		// On to the posted limit where there has been no speed study, mph.
		over: () => 7,
		// How high a mast arm hangs, m: 17 ft clear under the lowest face.
		armH: 6.0,
		slowWalk: WALK, railStop: 0.6, walkLine: 0.3, schoolWalk: null,
		// A school's street: 20 mph while the beacons flash, and the word SCHOOL in white like any other (7B.05, 3B.20).
		school: { mph: 20, kind: 'flash', paint: 'paint_white' },
		rules: { 'MA 4D.05 (unverified)': 'should', 'MA 4D.07 (unverified)': 'must', 'MA 4H.01 (unverified)': 'must' },
		unread: [],
	},
	ca: {
		name: 'Federal and California',
		over: (mph) => (mph <= 25 ? 10 : 7),
		// Yellow for a left turn of its own, taken as an approach at 25 mph.
		left: true,
		slowWalk: 2.8,
		// The same 17 ft (CA 4D.09), and a hair more for faces that are rounded down.
		armH: 6.02,
		// Stop lines at a railroad crossing 24 in wide (8C.03), the lines of a crosswalk at least 12 in (7C.01).
		railStop: 0.61, walkLine: 0.305,
		schoolWalk: 'paint_yellow',
		// 25 mph when children are present, never WHEN FLASHING, and the word in yellow beside such signs (7B.05, 7C.02).
		school: { mph: 25, kind: 'present', paint: 'paint_yellow' },
		rules: { 'CA 4F.17': 'must', 'CA 4F.01': 'must', 'CA 4D.09': 'should', 'CA 4I.06': 'should', 'CA 3C.02': 'should', 'CA 7C.01': 'must', 'CA 7B.03': 'must', 'CA 8B.04': 'must', 'CA 8C.03': 'must' },
		unread: [
			'2B.04, 2B.06, 2B.21: STOP on both sides of a wide one-way street, none at signals, limits from measured speeds (draft)',
			'2B.26, 2B.39: U-turn signs, and Keep Right at every opening of a median that is wide enough for it (draft)',
			'9E.01, 9E.09: bicycle lanes dotted 50 to 200 ft before a right turn, no curbs along them, shared-lane marks only up to 30 mph (draft)',
			'3B.02, 3B.05, 3B.07, 3B.21, 3B.23: raised markers, two-way left lanes, chevrons at exits, STOP on the road, arrows on ramps (chapter read as a final draft)',
			'3A.03, 3A.04: a black line inside double yellow lines, and lines 6 in wide, on state highways (read, but the build has no state highways yet)',
			'8C.02: the X left out between the track and a parallel highway less than 100 ft away (read, not checked yet)',
			'2C, 2D, 2E, 2F, 8E: not read. All figures: not read',
			'15 mph in alleys and 25 mph in residence districts: vehicle law, read as an extract only. The build posts neither',
		],
	},
};

export const packOf = (id = 'ma') => { const p = PACKS[id]; if (!p) throw new Error(`no rule pack called ${id}: there are ${Object.keys(PACKS).join(', ')}`); return p; };

/** What a pack adds for one signal. `seen` holds each approach's faces: height of the middle, and half the height. */
export function checkSignal(sig, pack, seen) {
	const out = [];
	const say = (rule, where, text) => { if (pack.rules[rule]) out.push({ level: pack.rules[rule], rule, text: `${where}: ${text}` }); };
	const at = (ap) => `${sig.name}, ${ap.bound}`;
	for (const ap of sig.approaches) {
		// 4F.17, 13d: without a speed study yellow is worked out for the limit and 7 mph from 30 mph up, and 10 at 25 and below.
		const p = sig.phases[ap.phase], v = (ap.mph + (ap.mph <= 25 ? 10 : 7)) * 1.46667, need = 1 + v / 20;
		if (!(p.yellow >= need - 0.05)) say('CA 4F.17', at(ap), `yellow ${p.yellow} s at ${ap.mph} mph, ${need.toFixed(1)} s needed`);
		// 4F.01, 04a: nobody may turn round into those who have a green arrow to the right.
		const h = ap.heading;
		if (ap.rightArrow) for (const o of sig.approaches) {
			// Whoever turns round ends in the street that the right turn enters: they come from its other side.
			const w = o.heading, right = [-h[1], h[0]];
			if (o.uturn && w[0] * right[0] + w[1] * right[1] < -0.7) say('CA 4F.01', at(o), 'a U-turn is allowed against a green arrow to the right');
		}
		// 4D.09, 01a: housings 17 ft over the road.
		for (const q of seen.get(ap) || []) if (q.mount !== 'post' && (q.cy - q.half) / FT < 16.99) say('CA 4D.09', at(ap), `${q.type} ${((q.cy - q.half) / FT).toFixed(1)} ft over the road`);
	}
	// 4I.06, 10a: 2.8 ft/s where many who cross are old or walk with difficulty.
	if (sig.slow) for (const c of sig.crosswalks) {
		const p = sig.phases[c.phase], end = p.fdw + p.yellow + p.red;
		if (end < c.len / FT / 2.8 - 0.01) say('CA 4I.06', sig.name, `${end.toFixed(1)} s to clear ${(c.len / FT).toFixed(0)} ft on ${c.phase} where people walk slowly`);
	}
	return out;
}

/** What a pack adds beside the streets. */
export function checkStreets({ net, crossings = [], signs = [] }, pack) {
	const out = [];
	const say = (rule, where, text) => { if (pack.rules[rule]) out.push({ level: pack.rules[rule], rule, text: `${where}: ${text}` }); };
	// 3C.02, 06a: more than a marked crosswalk where nothing stops fast traffic on four lanes and more.
	for (const n of net.nodes) if (n.ctl !== 'signal') for (const l of n.legs) {
		const e = l.e;
		if (e.ends[l.end].xw && !l.stops && e.sec.mph > 40 && e.sec.n * (e.oneway ? 1 : 2) >= 4 && e.vol >= 12000) say('CA 3C.02', e.name, `a crosswalk that nothing stops ${e.sec.mph} mph traffic for`);
	}
	for (const n of net.nodes) if (n.school) for (const l of n.legs) {
		const E = l.e.ends[l.end];
		if (!E.xw) continue;
		// 7C.01, 07: a marked crosswalk beside a school is yellow, and then so are the others at that junction.
		if (E.paint !== 'paint_yellow') say('CA 7C.01', l.e.name, 'a white crosswalk beside a school');
		// 7B.03: with nothing to stop the traffic it would need signs, which are not drawn: none is laid there.
		if (n.ctl !== 'signal' && !l.stops) say('CA 7B.03', l.e.name, 'a yellow crosswalk without a STOP sign or a signal, and without its signs');
	}
	if (pack.walkLine < 12 * 0.0254 - 1e-6) say('CA 7C.01', 'crosswalks', `lines ${(pack.walkLine / 0.0254).toFixed(1)} in wide, 12 in needed`);
	if (crossings.length && pack.railStop < 24 * 0.0254) say('CA 8C.03', 'railroad crossings', `stop lines ${(pack.railStop / 0.0254).toFixed(1)} in wide, 24 in needed`);
	// 8B.04, 05a: ours have gates, and no STOP sign stands with those.
	for (const x of crossings) if (signs.some((q) => q.e === x.e && q.code.startsWith('R1-1') && Math.abs(q.s - x.s) < 15)) say('CA 8B.04', x.e.name, 'a STOP sign at a crossing with gates');
	return out;
}
