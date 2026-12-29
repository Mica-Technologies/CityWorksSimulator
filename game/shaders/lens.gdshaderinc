// Signal lenses. UV is the place on the lens, -1 to 1. CUSTOM0: r shape (0 ball, 1 left arrow,
// 2 right arrow, 4 a bicycle, 3 a pedestrian face: hand, walking person and countdown, 5 the same behind a lattice of
// thin slats, 6 the inside of a visor), g which lamp of the site, b build where `kind` says none (0 even, 1 visible points). On a pedestrian
// face the walking person is the lamp after the hand, and the countdown has the hand's place in `digits`. COLOR is the
// lit colour.
#include "common.gdshaderinc"
#ifdef HUNG
#include "wind.gdshaderinc"
#endif
global uniform float day_in;
uniform float lit[160];
uniform float digits[160];
// What each lamp is and how its LEDs have failed, in one number: LampKind.pack.
uniform float kind[160];
uniform sampler2D symbols : filter_linear, repeat_disable;
varying flat vec4 what;
varying vec4 sunny;            // for the sun: which way the lens looks, and how much of it a mirror behind sends back
varying vec3 tint;
varying float shine;           // of the smooth cover, looked at straight

varying vec3 eye;              // from a pedestrian face to whoever looks: along its right, up, and out of it, in metres
const float FACE = 0.205;      // half as wide as a pedestrian face: Hardware.PED
const float TALL = 0.78;       // half the height of a symbol on it: 11 inches in all
const float POINTS = 0.066;    // from one point of light to the next
const int BULB = 1, RINGS = 2, ROWS = 3, FEW = 4, EVEN = 5;   // as in LampKind

void vertex() {
	what = CUSTOM0;
#ifdef HUNG
	blow(VERTEX, NORMAL, CUSTOM1, CUSTOM2, MODEL_MATRIX);
#endif
	eye = vec3(0.0, 0.0, 1.0);
	if (what.x > 4.5 && what.x < 5.5) {
		vec3 to = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
		eye = vec3(dot(to, cross(vec3(0.0, 1.0, 0.0), NORMAL)), to.y, dot(to, NORMAL));
	}
}

float seg(vec2 p, vec2 a, vec2 b, float r) {
	vec2 q = p - a, d = b - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r;
}
// A left arrow, as on a real lens: an open head of two bars that meet in a point, and a shaft that stops short of it.
const float BAR = 0.098;            // half the width of a bar
float arrow(vec2 p) {
	const vec2 TIP = vec2(-0.80, 0.0), END = vec2(0.02, 0.80);
	const vec2 WAY = normalize(END - TIP);
	vec2 q = vec2(p.x, abs(p.y)) - TIP;
	float along = dot(q, WAY), off = dot(q, vec2(-WAY.y, WAY.x));
	float head = max(abs(off) - BAR, along - length(END - TIP));
	float shaft = max(abs(p.y) - BAR, abs(p.x - 0.345) - 0.515);
	return min(head, shaft);
}
// How far from the middle of the nearest LED of a ball, in steps between them: they sit in rings, six more to each. `cell`
// says which one that is, and `mid` where.
float rings(vec2 p, float count, out vec2 cell, out vec2 mid) {
	float k = floor(length(p) * count + 0.5);
	float ring = k / count;
	float most = max(6.0 * k, 1.0);
	float turn = atan(p.y, p.x) / TAU * most + 0.37 * k;
	float a = (floor(turn + 0.5) - 0.37 * k) / most * TAU;
	cell = vec2(k, mod(floor(turn + 0.5), most));
	mid = ring * vec2(cos(a), sin(a));
	return length(p - mid) * count;
}
// The LEDs of a dotted module that are out: 1 where one still burns. They hang on strings, so they mostly go by the arc, the row or
// the block. `cell` and `mid` as from rings, `how` and `much` as LampKind.gone has them. From far off (`far`) single ones are
// no longer seen, and it is only the darker for them.
float burning(vec2 p, vec2 cell, vec2 mid, int how, float much, float dice, float far) {
	float share = much / 15.0 * 0.62;
	float salt = floor(dice * 256.0);
	float own = hash(cell + vec2(salt * 7.0, salt));
	float specks = mix(step(share, own), 1.0 - share, far);
	if (how == 1) return specks;
	float stray = mix(step(0.035, own), 0.97, far);
	float turn = dice * TAU * 3.0;
	if (how == 2) {
		// Arcs of three to eight at the rim, two rings deep where it is bad.
		float round_ = atan(mid.y, mid.x) / TAU + 0.5;
		float piece = hash(vec2(floor(round_ * 11.0 + dice * 5.0), salt));
		float from = 1.0 - (0.12 + share * 0.45) * (0.5 + piece);
		float gone = step(piece, 0.35 + share * 0.5) * step(from, length(mix(mid, p, far)));
		return stray * (1.0 - gone);
	}
	if (how == 3) {
		// The middle, and from there down: what is left is a broken ring.
		vec2 q = mix(mid, p, far);
		float edge = sqrt(share) * 0.72 + 0.14 * (own - 0.5) * (1.0 - far);
		float hole = min(length(q + vec2(0.0, 0.08)), max(abs(q.x) * 1.2, -q.y * 0.7));
		return stray * mix(step(edge, hole), smoothstep(edge - 0.1, edge + 0.1, hole), far);
	}
	if (how == 4) {
		// A block from one edge, with steps in its border where one string ends and the next begins.
		vec2 q = dice < 0.4 ? mid : (dice < 0.6 ? -mid : (dice < 0.8 ? mid.yx : -mid.yx));
		float border = 1.0 - 2.0 * share + 0.20 * (hash(vec2(floor(q.x * 2.6), salt)) - 0.5);
		return stray * step(q.y, border);
	}
	if (how >= 5) {
		// Whole strings, two rows each. A loose one comes and goes, slowly and out of step.
		float row = floor(mid.y * 4.5 + 20.0);
		float first = floor(dice * 9.0) + 15.0;
		float n = floor(share * 6.5) + 1.0;
		float gone = step(first, row) * step(row, first + n - 1.0) + step(first - 9.0, row) * step(row, first + n - 10.0);
		if (how == 6) gone *= step(0.42, hash(vec2(floor(TIME * 1.7 + row * 0.31), row + salt)));
		return stray * (1.0 - min(gone, 1.0));
	}
	return 1.0;
}
float box(vec2 p, vec2 half_, float r) {
	vec2 q = abs(p) - half_ + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
// A bicycle, front wheel to the left.
float bicycle(vec2 p) {
	float w = 0.052;
	p.y += 0.06;
	float d = min(abs(length(p - vec2(-0.45, -0.20)) - 0.29), abs(length(p - vec2(0.45, -0.20)) - 0.29)) - w;
	d = min(d, seg(p, vec2(0.45, -0.20), vec2(0.04, -0.20), w));
	d = min(d, seg(p, vec2(0.04, -0.20), vec2(0.20, 0.30), w));
	d = min(d, seg(p, vec2(0.45, -0.20), vec2(0.20, 0.20), w));
	d = min(d, seg(p, vec2(0.18, 0.20), vec2(-0.29, 0.20), w));
	d = min(d, seg(p, vec2(0.04, -0.20), vec2(-0.28, 0.20), w));
	d = min(d, seg(p, vec2(-0.45, -0.20), vec2(-0.25, 0.42), w));
	d = min(d, seg(p, vec2(0.10, 0.33), vec2(0.30, 0.33), w * 1.3));
	d = min(d, seg(p, vec2(-0.25, 0.42), vec2(-0.44, 0.42), w));
	return d;
}
// The raised hand and the walking person of WalkSymbols: how far p is from the edge of each, p in half heights.
vec2 symbol(vec2 p) {
	const vec2 COVERS = vec2(1.5, 2.25);
	vec2 past = max(abs(p) - COVERS * 0.5 * vec2(0.99, 0.99), 0.0);
	return texture(symbols, vec2(0.5 + p.x / COVERS.x, 0.5 - p.y / COVERS.y)).rg - 0.5 + length(past);
}
// A stroke along x of half length l, with pointed ends.
float bar(vec2 p, float l) {
	p = abs(p);
	return max(p.y - 0.052, (p.x + p.y - l) * 0.7071);
}
// A number of seven strokes, nearly as tall as the hand: x how far from what is lit, y from any stroke.
vec2 digit(vec2 p, int n) {
	int m = int[11](119, 18, 93, 91, 58, 107, 111, 82, 127, 123, 0)[clamp(n, 0, 10)];
	const float x = 0.165, y = 0.630, gap = 0.014;
	float s[7] = float[7](
		bar(p + vec2(0.0, y), x - gap),
		bar(vec2(p.y + y * 0.5, p.x - x), y * 0.5 - gap),
		bar(vec2(p.y + y * 0.5, p.x + x), y * 0.5 - gap),
		bar(p, x - gap),
		bar(vec2(p.y - y * 0.5, p.x - x), y * 0.5 - gap),
		bar(vec2(p.y - y * 0.5, p.x + x), y * 0.5 - gap),
		bar(p - vec2(0.0, y), x - gap));
	vec2 d = vec2(9.0);
	for (int i = 0; i < 7; i++) {
		d.y = min(d.y, s[i]);
		if ((m & (1 << i)) != 0) d.x = min(d.x, s[i]);
	}
	return d;
}
// How much of a row of thin slats lies between two places, a and b, on its way across them.
float slats(float a, float b, float px) {
	float every = 0.022, thick = 0.0008;
	float w = abs(b - a) + thick;
	float off = abs(fract((a + b) * 0.5 / every - 0.5) - 0.5) * every;
	return mix(clamp(0.5 + (w * 0.5 - off) / px, 0.0, 1.0), min(w / every, 1.0), smoothstep(0.25, 0.7, px / every));
}

// The eye opens wider as the day goes, so a lamp burns lower then.
float strength() { return mix(0.52, 0.83, smoothstep(0.15, 0.9, day_in)); }

void fragment() {
	sunny = vec4(NORMAL, 0.0);
	tint = vec3(0.0);
	shine = 0.0016;
	if (what.x > 5.5) {
		// The inside of a visor: dull black, and coloured by its own lamp, most of all beside the lens. UV.y is how far out.
		ALBEDO = vec3(0.016);
		ROUGHNESS = 1.0;
		SPECULAR = 0.1;
		AO = 0.5;
		EMISSION = COLOR.rgb * lit[int(what.y + 0.5)] * strength() * (COLOR.g > COLOR.r ? 0.55 : 0.30) * (1.0 - UV.y) * (1.0 - UV.y);
	} else {
		int shape = int(what.x + 0.5);
		int n = int(what.y + 0.5);
		vec2 p = UV;
		float px = max(fwidth(p.x) + fwidth(p.y), 0.0005) * 0.6;
		float r = length(p);
		float on = lit[n];
		float d = r - 1.0;
		if (shape == 1) d = arrow(p);
		else if (shape == 2) d = arrow(vec2(-p.x, p.y));
		else if (shape == 4) d = bicycle(p);
		vec3 c = COLOR.rgb;
		// Which build it is, and what is wrong with it.
		int all = int(kind[n]);
		float dice = fract(kind[n]);
		int make = all % 8, how = all / 8 % 8;
		float much = float(all / 64);
		if (make == 0) make = what.z > 0.5 ? (shape == 3 || shape == 5 ? ROWS : RINGS) : EVEN;
		bool filament = make == BULB, dotted = make == RINGS || make == ROWS;
		float ghost = 0.0, behind = 0.0, points = 1.0;
		vec3 shade = vec3(0.013, 0.011, 0.009);
		bool ped = shape == 3 || shape == 5;
		if (ped) {
			if (shape == 5) {
				// The slats stand out before the face, on the slant both ways, each thin and as deep as they are apart.
				// So they hide next to nothing from straight ahead, and nearly all from well to the side.
				vec2 to = eye.xy / max(eye.z, 0.001);
				vec2 a = p * FACE + to * 0.026, b = p * FACE + to * 0.048;
				float w = px * FACE;
				behind = 1.0 - (1.0 - slats((a.x + a.y) * 0.7071, (b.x + b.y) * 0.7071, w)) * (1.0 - slats((a.x - a.y) * 0.7071, (b.x - b.y) * 0.7071, w));
			}
			// The two symbols share the left half, as in a real module, and the numbers have the right.
			p *= 1.13;
			px *= 1.13;
			// Points of light with dark between them, or an even face. A point is there whole or not at all.
			if (dotted && px < 0.024) {
				vec2 row = p / POINTS;
				float shift = 0.5 * mod(floor(row.y), 2.0);
				vec2 mid = vec2(floor(row.x + shift) + 0.5 - shift, floor(row.y) + 0.5);
				points = mix(1.5 * smoothstep(0.42, 0.26, length(row - mid)), 0.7, smoothstep(0.013, 0.024, px));
				p = mid * POINTS;
			}
			if (p.x > 0.03) {
				filament = false;          // the numbers are of LEDs, and were put in later
				float left = digits[n];
				int v = int(max(left, 0.0) + 0.5);
				on = left >= 0.0 ? 1.0 : 0.0;
				vec2 q = p - vec2(0.56, 0.0);
				vec2 e = min(digit(q - vec2(0.25, 0.0), v % 10), digit(q + vec2(0.25, 0.0), v >= 10 ? v / 10 : 10));
				d = e.x;
				ghost = e.y;
				shade *= 0.45;
			} else {
				vec2 both = symbol((p + vec2(0.56, 0.0)) / TALL) * TALL;
				float dh = both.x, dw = both.y;
				bool walk = lit[n + 1] > on;
				d = walk ? dw : dh;
				on = max(on, lit[n + 1]);
				if (walk) c = vec3(1.05, 1.40, 1.65);
				ghost = min(dh, dw);
			}
			ghost = clamp(0.5 - ghost / px, 0.0, 1.0) * min(points, 1.0);
		}
		float face = clamp(0.5 - d / px, 0.0, 1.0);
		bool round_lens = !ped;
		if (round_lens && r > 1.0) discard;
		// Points of light, seen close up; an even disc farther away. Those that have failed show from much farther.
		float dots = 0.0, core = 0.0, alive = 1.0;
		float close = round_lens && dotted ? smoothstep(0.10, 0.03, px) : 0.0;
		if (round_lens && dotted) {
			vec2 cell, mid;
			float to;
			if (shape == 0 && make == RINGS) {
				to = rings(p, 8.6, cell, mid);
				dots = smoothstep(0.50, 0.20, to);
			} else {
				vec2 every = shape == 0 ? vec2(6.2, 8.6) : vec2(10.2);
				vec2 g = p * every;
				if (make == RINGS || shape != 0) g.x += 0.5 * mod(floor(g.y), 2.0);
				cell = floor(g);
				mid = p + (cell + 0.5 - g) / every;
				to = length(g - cell - 0.5);
				dots = smoothstep(0.52, 0.22, to);
			}
			core = smoothstep(0.24, 0.05, to) * close;
			if (how > 0) alive = burning(p, cell, mid, how, much, dice, smoothstep(0.10, 0.30, px));
		}
		float glow = face * alive * mix(1.0, 0.24 + 1.50 * dots, close);
		// The others have their LEDs far back behind a cover with a weave molded into it, fine or coarse.
		float weave = 0.0, spots = 0.0;
		if (round_lens && !dotted && !filament) {
			vec2 w = p * (make == FEW ? 21.0 : 34.0);
			w.x += 0.5 * mod(floor(w.y), 2.0);
			weave = smoothstep(0.55, 0.15, length(fract(w) - 0.5)) * smoothstep(make == FEW ? 0.035 : 0.022, 0.008, px);
			glow *= mix(1.0, make == FEW ? 0.72 + 0.60 * weave : 0.80 + 0.42 * weave, smoothstep(make == FEW ? 0.035 : 0.022, 0.008, px));
			// A few strong ones, one in the middle and six round it: a soft spot of light for each, in a glow that runs out
			// toward the rim.
			if (make == FEW && shape == 0) {
				float turn = (fract(atan(p.y, p.x) / TAU * 6.0 + 0.5) - 0.5) * TAU / 6.0;
				vec2 q = r * vec2(cos(turn), sin(turn)) - vec2(0.44, 0.0);
				spots = (exp(-32.0 * r * r) + exp(-32.0 * dot(q, q))) * smoothstep(0.09, 0.025, px);
				glow *= mix(0.62 + 0.42 * exp(-2.4 * r * r) + 0.42 * spots, 1.0, smoothstep(0.03, 0.12, px));
				core = 0.30 * spots;
			}
		}
		// The picture takes the colour out of a bright green sooner than out of the others. So a green ball is hot only in its
		// middle and falls off to a deep green, and from down the street it is all of one brightness, enough to show through
		// the haze.
		bool green = c.g > c.r && !ped;
		if (shape == 0) glow *= green ? mix(0.26 + 1.0 * exp(-3.4 * r * r), 1.5, smoothstep(0.12, 0.5, px)) : mix(1.0, 0.70, smoothstep(0.35, 1.0, r));
		// The light behind an even face is not quite even.
		if (ped) glow *= points * (1.0 + 0.13 * sin(p.x * 23.0 + 2.0 * sin(p.y * 13.0)) * sin(p.y * 19.0 + 1.7 * sin(p.x * 11.0)) * smoothstep(0.05, 0.015, px));
		float ribs = 0.0;
		float tired = filament ? much / 15.0 : 0.0;
		if (filament) {
			// It dulls as its glass blackens and its mirror clouds, and one that is not hot yet, or no longer, is redder.
			c *= mix(vec3(1.0, 0.50, 0.15), vec3(1.0), clamp(on * 1.6, 0.0, 1.0)) * mix(vec3(1.0), vec3(0.96, 0.84, 0.62), tired);
			c *= 1.0 - 0.30 * tired;
		}
		if (filament && ped) {
			// Two bulbs behind one plate: a warm blotch behind each half of the symbol, dull at the ends.
			vec2 q = p + vec2(0.56, 0.0);
			c = mix(c, vec3(1.0, 0.72, 0.42) * max(c.r, c.b) * 0.8, 0.22);
			glow *= 0.52 + 0.62 * max(exp(-5.0 * dot(q - vec2(0.03, 0.34), q - vec2(0.03, 0.34))), exp(-5.0 * dot(q + vec2(0.03, 0.34), q + vec2(0.03, 0.34))));
		} else if (filament) {
			// A bulb in a mirror behind moulded glass: brightest in the middle, warmer than an LED, with the ribs and
			// beads of the lens over it.
			vec2 h = p * 17.0;
			h.x += 0.5 * mod(floor(h.y), 2.0);
			h = abs(fract(h) - 0.5);
			ribs = 1.15 - 2.0 * max(h.x * 0.87 + h.y * 0.5, h.y);
			c = mix(c, vec3(1.0, 0.62, 0.22), 0.05);
			glow = face * (0.30 + 1.15 * exp(-r * r * 2.2)) * mix(1.0, 0.70 + 0.55 * ribs, smoothstep(0.10, 0.03, px)) * 0.72;
			// The mirror throws the wire's picture about: never the same twice, and a darker ring round the bulb itself.
			float blotch = sin(p.x * 5.1 + dice * 40.0 + 1.6 * sin(p.y * 3.7 + dice * 9.0)) * sin(p.y * 4.3 + dice * 23.0);
			glow *= 1.0 + (0.20 * blotch - 0.22 * exp(-60.0 * (r - 0.24) * (r - 0.24))) * smoothstep(0.30, 0.06, px);
		}
		// Unlit, a lens is a dark tint of its colour behind a clear cover.
		float cut = 0.5 + 0.5 * sin(p.x * 95.0) * sin(p.y * 95.0);
		vec3 off = round_lens ? c * mix(0.20, 0.05, night) * mix(1.0, 0.65 + 0.7 * cut, smoothstep(0.05, 0.015, px)) + 0.004 : vec3(0.008);
		// LEDs that show do so when they are out as well, dull behind the clear cover, on a dark board.
		if (dotted && round_lens) off = c * mix(1.0, 0.45 + 1.7 * dots, close) * mix(0.16, 0.04, night) + 0.004;
		if (!dotted && round_lens) off *= 1.0 + 0.5 * weave + 0.6 * spots;
		if (filament && !ped) off = shape == 0 ? c * mix(0.17 + 0.12 * ribs, 0.04, night) : mix(vec3(0.008), c * 0.16, face);
		// The cover of an arrow is black but for the arrow, which can just be made out when it is dark.
		if (shape == 1 || shape == 2) off = mix(vec3(0.006), c * mix(0.10, 0.03, night) * mix(1.0, 0.45 + 1.7 * dots, close), face);
		// Symbols that are out are a shade lighter than the face, so that they can just be made out from near by. From
		// across the street they should not be: MUTCD 4I.02.
		if (ped) off += ghost * shade * smoothstep(0.09, 0.03, px);
		ALBEDO = mix(off * (1.0 - 0.6 * on * face), vec3(0.010), behind);
		// The cover is smooth, but it sits deep in a visor that is black inside, which keeps most of the sky, the sun and the
		// street lights off it, and more so toward the top. An unlit lens that shines looks like a lit one.
		ROUGHNESS = mix(0.45, 0.9, behind);
		SPECULAR = mix(round_lens ? mix(0.40, 0.12, smoothstep(-0.6, 0.3, p.y)) : 0.25, 0.15, behind);
		shine = 0.16 * SPECULAR * SPECULAR;
		AO = round_lens ? mix(0.55, 0.25, 0.5 + 0.5 * p.y) : 0.7;
		AO_LIGHT_AFFECT = 0.5;
		if (round_lens) {
			// The sun low behind whoever looks: the mirror behind a bulb sends it back through the colored glass, as if it were lit.
			sunny = vec4(NORMAL, filament ? 1.0 : (dotted ? 0.05 : 0.08));
			tint = COLOR.rgb * face * (filament ? 0.75 + 0.5 * ribs : 1.0);
		}
		if (round_lens) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(-p.x, p.y, 0.0, 0.0)).xyz * 0.35);
		// The picture turns a colour paler the brighter it is: at about 1, after the exposure, a lamp is as bright as it can be
		// and still red, amber or green, and at 4 every one of them is white. One that is only a pixel or two across is a little
		// brighter, to be seen from down the street.
		float power = strength() * (1.0 + 0.35 * smoothstep(0.3, 1.3, px));
		if (ped) glow = (glow + 0.03 * exp(-14.0 * max(d, 0.0))) * (1.0 - behind);
		// Orange turns to salmon sooner than red does, and a wide even face is seen from close by.
		if (ped && c.r > c.b) power *= mix(0.80, 0.46, smoothstep(0.15, 0.9, day_in));
		// In the dark the middle of a lens is nearly white hot, and its colour is in the rim and the glow around it.
		if (round_lens) power *= 1.0 + night * (shape == 0 ? 3.6 + 5.0 * exp(-r * r * 3.0) : 1.1) * (1.0 + 3.0 * mist);
		EMISSION = (c + (0.30 * core) * (vec3(max(c.r, c.g)) - c)) * glow * on * power;
	}
}

// As the engine lights everything else, and the mirror behind a bulb on top of it.
void light() {
	vec3 h = normalize(VIEW + LIGHT);
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0), nv = max(abs(dot(NORMAL, VIEW)), 0.0001);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	vec3 come = ATTENUATION * LIGHT_COLOR;
	float grazing = 2.0 * lh * lh * ROUGHNESS - 0.5;
	DIFFUSE_LIGHT += (1.0 + grazing * pow(1.0 - nv, 5.0)) * (1.0 + grazing * pow(1.0 - nl, 5.0)) * nl / PI * come;
	float a = ROUGHNESS * ROUGHNESS;
	float k = nh * nh * (a * a - 1.0) + 1.0;
	float f = shine + (clamp(50.0 * shine, 0.0, 1.0) - shine) * pow(1.0 - lh, 5.0);
	SPECULAR_LIGHT += nl * a * a / (PI * k * k) * 0.5 / mix(2.0 * nl * nv, nl + nv, a) * f * SPECULAR_AMOUNT * come;
	if (LIGHT_IS_DIRECTIONAL && sunny.w > 0.0) {
		float in_ = smoothstep(0.84, 0.98, dot(sunny.xyz, LIGHT));
		float out_ = smoothstep(0.90, 0.99, dot(LIGHT, VIEW)) * 0.6 + smoothstep(0.82, 0.98, dot(sunny.xyz, VIEW)) * 0.4;
		SPECULAR_LIGHT += tint * sunny.w * in_ * out_ * come / PI * 0.45;
	}
}
