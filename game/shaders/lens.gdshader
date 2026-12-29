shader_type spatial;
// Signal lenses. UV is the place on the lens, -1 to 1. CUSTOM0: r shape (0 ball, 1 left arrow,
// 2 right arrow, 4 a bicycle, 3 a pedestrian face: hand, walking person and countdown, 5 the same behind a lattice of
// thin slats), g which lamp of the site, b build (0 even, 1 visible points). On a pedestrian face the walking person is
// the lamp after the hand, and the countdown has the hand's place in `digits`. COLOR is the lit colour.
render_mode cull_disabled;
#include "common.gdshaderinc"
global uniform float day_in;
uniform float lit[160];
uniform float digits[160];
uniform float bulb[160];
varying flat vec4 what;

varying vec3 eye;              // from a pedestrian face to whoever looks: along its right, up, and out of it, in metres
const float FACE = 0.205;      // half as wide as a pedestrian face: Hardware.PED

void vertex() {
	what = CUSTOM0;
	eye = vec3(0.0, 0.0, 1.0);
	if (what.x > 4.5) {
		vec3 to = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
		eye = vec3(dot(to, cross(vec3(0.0, 1.0, 0.0), NORMAL)), to.y, dot(to, NORMAL));
	}
}

float seg(vec2 p, vec2 a, vec2 b, float r) {
	vec2 q = p - a, d = b - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r;
}
float arrow(vec2 p) {
	// A left arrow: a shaft with a broad head.
	float d = max(abs(p.y) - 0.105, max(p.x - 0.72, -p.x - 0.25));
	vec2 q = vec2(p.x + 0.74, abs(p.y));
	float head = max(dot(q, normalize(vec2(-1.0, 0.92))), p.x + 0.12);
	float notch = -max(dot(vec2(p.x + 0.42, abs(p.y)), normalize(vec2(-1.0, 0.92))), 0.0);
	return min(d, max(head, notch));
}
float box(vec2 p, vec2 half_, float r) {
	vec2 q = abs(p) - half_ + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
// A limb that narrows from ra to rb.
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 q = p - a, d = b - a;
	float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0);
	return length(q - d * h) - mix(ra, rb, h);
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
// Both symbols are about one unit wide and stand from -0.85 to 0.85.
float hand(vec2 p) {
	float d = box(p - vec2(0.045, -0.33), vec2(0.275, 0.31), 0.11);
	d = min(d, box(p - vec2(0.045, -0.70), vec2(0.205, 0.15), 0.04));
	d = min(d, limb(p, vec2(-0.158, -0.10), vec2(-0.205, 0.50), 0.072, 0.062));
	d = min(d, limb(p, vec2(-0.022, -0.10), vec2(-0.040, 0.74), 0.072, 0.063));
	d = min(d, limb(p, vec2(0.118, -0.10), vec2(0.135, 0.68), 0.072, 0.062));
	d = min(d, limb(p, vec2(0.250, -0.10), vec2(0.300, 0.44), 0.068, 0.056));
	d = min(d, limb(p, vec2(-0.10, -0.52), vec2(-0.335, -0.20), 0.115, 0.080));
	d = min(d, limb(p, vec2(-0.335, -0.20), vec2(-0.46, 0.05), 0.080, 0.058));
	return d;
}
// He leans the way he goes, to the left.
float walker(vec2 p) {
	float d = length(p - vec2(-0.13, 0.715)) - 0.130;
	d = min(d, limb(p, vec2(-0.055, 0.42), vec2(0.075, 0.02), 0.125, 0.112));
	d = min(d, limb(p, vec2(0.045, 0.0), vec2(-0.135, -0.36), 0.108, 0.080));
	d = min(d, limb(p, vec2(-0.135, -0.36), vec2(-0.285, -0.76), 0.080, 0.058));
	d = min(d, limb(p, vec2(-0.285, -0.79), vec2(-0.41, -0.775), 0.052, 0.040));
	d = min(d, limb(p, vec2(0.09, 0.0), vec2(0.175, -0.38), 0.105, 0.078));
	d = min(d, limb(p, vec2(0.175, -0.38), vec2(0.385, -0.70), 0.078, 0.056));
	d = min(d, limb(p, vec2(0.385, -0.70), vec2(0.335, -0.815), 0.052, 0.042));
	d = min(d, limb(p, vec2(-0.115, 0.455), vec2(-0.265, 0.165), 0.066, 0.056));
	d = min(d, limb(p, vec2(-0.265, 0.165), vec2(-0.43, 0.225), 0.054, 0.045));
	d = min(d, limb(p, vec2(0.015, 0.455), vec2(0.235, 0.215), 0.066, 0.056));
	d = min(d, limb(p, vec2(0.235, 0.215), vec2(0.345, 0.01), 0.054, 0.045));
	return d;
}
// A number of seven strokes, nearly as tall as the hand: x how far from what is lit, y from any stroke.
vec2 digit(vec2 p, int n) {
	int m = int[11](119, 18, 93, 91, 58, 107, 111, 82, 127, 123, 0)[clamp(n, 0, 10)];
	float x = 0.165, y = 0.745, g = 0.045, w = 0.060;
	float s[7] = float[7](
		seg(p, vec2(-x + g, -y), vec2(x - g, -y), w),
		seg(p, vec2(x, -g), vec2(x, -y + g), w),
		seg(p, vec2(-x, -g), vec2(-x, -y + g), w),
		seg(p, vec2(-x + g, 0.0), vec2(x - g, 0.0), w),
		seg(p, vec2(x, y - g), vec2(x, g), w),
		seg(p, vec2(-x, y - g), vec2(-x, g), w),
		seg(p, vec2(-x + g, y), vec2(x - g, y), w));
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

void fragment() {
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
	float ghost = 0.0, behind = 0.0;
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
		if (p.x > 0.03) {
			float left = digits[n];
			int v = int(max(left, 0.0) + 0.5);
			on = left >= 0.0 ? 1.0 : 0.0;
			vec2 q = p - vec2(0.56, 0.0);
			vec2 e = min(digit(q - vec2(0.25, 0.0), v % 10), digit(q + vec2(0.25, 0.0), v >= 10 ? v / 10 : 10));
			d = e.x;
			ghost = e.y;
		} else {
			float dh = hand(p + vec2(0.56, 0.0)), dw = walker(p + vec2(0.56, 0.0));
			bool walk = lit[n + 1] > on;
			d = walk ? dw : dh;
			on = max(on, lit[n + 1]);
			if (walk) c = vec3(1.05, 1.40, 1.65);
			ghost = min(dh, dw);
		}
		ghost = clamp(0.5 - ghost / px, 0.0, 1.0);
	}
	float face = clamp(0.5 - d / px, 0.0, 1.0);
	bool round_lens = !ped;
	if (round_lens && r > 1.0) discard;
	// Points of light, seen close up; an even disc farther away.
	vec2 g = p * (round_lens ? 11.0 : 24.0);
	g.x += 0.5 * mod(floor(g.y), 2.0);
	float dots = smoothstep(0.52, 0.22, length(fract(g) - 0.5));
	float close = (round_lens ? smoothstep(0.10, 0.03, px) : smoothstep(0.024, 0.010, px)) * what.z;
	float glow = face * mix(1.0, 0.45 + 1.15 * dots, close);
	if (shape == 0) glow *= mix(1.0, 0.72, smoothstep(0.55, 1.0, r));
	bool filament = shape <= 2 && bulb[n] > 0.5;
	float ribs = 0.0;
	if (filament) {
		// A bulb in a mirror behind moulded glass: brightest in the middle, warmer than an LED, with the ribs and
		// beads of the lens over it.
		vec2 h = p * vec2(9.0, 15.0);
		ribs = abs(fract(h.x) - 0.5) + abs(fract(h.y) - 0.5);
		c = mix(c, vec3(1.0, 0.62, 0.22), 0.05);
		glow = face * (0.30 + 1.15 * exp(-r * r * 2.2)) * mix(1.0, 0.70 + 0.55 * ribs, smoothstep(0.10, 0.03, px)) * 0.72;
	}
	// Unlit, a lens is a dark tint of its colour behind a clear cover.
	vec3 off = round_lens ? c * 0.05 + 0.007 : vec3(0.012);
	if (filament) off = shape == 0 ? c * mix(0.10 + 0.08 * ribs, 0.02, night) : mix(vec3(0.008), c * 0.16, face);
	// Symbols that are out are a shade lighter than the face, so that they can just be made out from near by. From
	// across the street they should not be: MUTCD 4I.02.
	if (ped) off += ghost * 0.013 * smoothstep(0.09, 0.03, px);
	ALBEDO = mix(off * (1.0 - 0.6 * on), vec3(0.010), behind);
	// The cover is smooth, but it sits deep in a visor that is black inside, which keeps most of the sky, the sun and the
	// street lights off it, and more so toward the top. An unlit lens that shines looks like a lit one.
	ROUGHNESS = mix(0.45, 0.9, behind);
	SPECULAR = mix(0.25, 0.15, behind);
	AO = round_lens ? mix(0.55, 0.25, 0.5 + 0.5 * p.y) : 0.7;
	AO_LIGHT_AFFECT = 0.5;
	if (round_lens) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(-p.x, p.y, 0.0, 0.0)).xyz * 0.35);
	// The picture turns a colour paler the brighter it is: at about 1, after the exposure, a lamp is as bright as it can be
	// and still red, amber or green, and at 4 every one of them is white. The eye opens wider as the day goes, so a lamp
	// burns lower then. One that is only a pixel or two across is a little brighter, to be seen from down the street.
	float power = mix(0.42, 0.83, smoothstep(0.15, 0.9, day_in)) * (1.0 + 0.35 * smoothstep(0.3, 1.3, px));
	if (ped) glow = (glow + 0.03 * exp(-14.0 * max(d, 0.0))) * (1.0 - behind);
	EMISSION = c * glow * on * power;
}
