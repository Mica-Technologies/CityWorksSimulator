shader_type spatial;
// Signal lenses. UV is the place on the lens, -1 to 1. CUSTOM0: r shape (0 ball, 1 left arrow,
// 2 right arrow, 4 a bicycle, 3 a pedestrian face: hand, walking person and countdown), g which lamp of the site,
// b build (0 even, 1 visible points), a the place of the countdown. On a pedestrian face the walking
// person is the lamp after the hand. COLOR is the lit colour.
render_mode cull_disabled;
#include "common.gdshaderinc"
uniform float lit[160];
uniform float digits[160];
uniform float bulb[160];
varying flat vec4 what;

void vertex() { what = CUSTOM0; }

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
	float d = box(p - vec2(0.05, -0.36), vec2(0.285, 0.34), 0.13);
	d = min(d, box(p - vec2(0.05, -0.70), vec2(0.20, 0.15), 0.05));
	d = min(d, limb(p, vec2(-0.165, -0.15), vec2(-0.235, 0.52), 0.068, 0.060));
	d = min(d, limb(p, vec2(-0.015, -0.10), vec2(-0.045, 0.76), 0.070, 0.062));
	d = min(d, limb(p, vec2(0.135, -0.10), vec2(0.150, 0.70), 0.070, 0.062));
	d = min(d, limb(p, vec2(0.272, -0.15), vec2(0.330, 0.44), 0.062, 0.054));
	d = min(d, limb(p, vec2(-0.12, -0.50), vec2(-0.46, -0.02), 0.100, 0.062));
	return d;
}
float walker(vec2 p) {
	float d = length(p - vec2(-0.03, 0.72)) - 0.125;
	d = min(d, limb(p, vec2(0.02, 0.40), vec2(0.045, 0.02), 0.135, 0.105));
	d = min(d, limb(p, vec2(0.00, -0.02), vec2(-0.15, -0.38), 0.092, 0.070));
	d = min(d, limb(p, vec2(-0.15, -0.38), vec2(-0.27, -0.78), 0.070, 0.052));
	d = min(d, limb(p, vec2(-0.27, -0.79), vec2(-0.40, -0.76), 0.050, 0.040));
	d = min(d, limb(p, vec2(0.07, -0.02), vec2(0.15, -0.40), 0.092, 0.070));
	d = min(d, limb(p, vec2(0.15, -0.40), vec2(0.38, -0.70), 0.068, 0.050));
	d = min(d, limb(p, vec2(0.38, -0.70), vec2(0.33, -0.82), 0.048, 0.038));
	d = min(d, limb(p, vec2(-0.07, 0.44), vec2(-0.27, 0.16), 0.060, 0.050));
	d = min(d, limb(p, vec2(-0.27, 0.16), vec2(-0.45, 0.20), 0.048, 0.040));
	d = min(d, limb(p, vec2(0.11, 0.44), vec2(0.29, 0.17), 0.060, 0.050));
	d = min(d, limb(p, vec2(0.29, 0.17), vec2(0.35, -0.08), 0.048, 0.040));
	return d;
}
float digit(vec2 p, int n) {
	int m = int[10](119, 18, 93, 91, 58, 107, 111, 82, 127, 123)[clamp(n, 0, 9)];
	float d = 9.0;
	float w = 0.050;
	if ((m & 64) != 0) d = min(d, seg(p, vec2(-0.12, 0.66), vec2(0.12, 0.66), w));
	if ((m & 32) != 0) d = min(d, seg(p, vec2(-0.175, 0.58), vec2(-0.175, 0.08), w));
	if ((m & 16) != 0) d = min(d, seg(p, vec2(0.175, 0.58), vec2(0.175, 0.08), w));
	if ((m & 8) != 0) d = min(d, seg(p, vec2(-0.12, 0.0), vec2(0.12, 0.0), w));
	if ((m & 4) != 0) d = min(d, seg(p, vec2(-0.175, -0.08), vec2(-0.175, -0.58), w));
	if ((m & 2) != 0) d = min(d, seg(p, vec2(0.175, -0.08), vec2(0.175, -0.58), w));
	if ((m & 1) != 0) d = min(d, seg(p, vec2(-0.12, -0.66), vec2(0.12, -0.66), w));
	return d;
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
	float ghost = 0.0;
	if (shape == 3) {
		// The two symbols share the left half, as in a real module, and the numbers have the right.
		p *= 1.22;
		px *= 1.22;
		float dh = hand(p + vec2(0.56, 0.0)), dw = walker(p + vec2(0.56, 0.0));
		bool walk = lit[n + 1] > on;
		d = walk ? dw : dh;
		on = max(on, lit[n + 1]);
		if (walk) c = vec3(0.86, 0.93, 1.0);
		float left = digits[int(what.w + 0.5)];
		if (p.x > 0.03) {
			int v = int(max(left, 0.0) + 0.5);
			c = COLOR.rgb;
			on = left >= 0.0 ? 1.0 : 0.0;
			vec2 q = p - vec2(0.56, 0.0);
			q.x -= q.y * 0.05;
			d = digit(q - vec2(0.255, 0.0), v % 10);
			if (v >= 10) d = min(d, digit(q + vec2(0.255, 0.0), v / 10));
			ghost = 0.0;
		} else {
			ghost = clamp(0.5 - min(dh, dw) / px, 0.0, 1.0);
		}
	}
	float face = clamp(0.5 - d / px, 0.0, 1.0);
	bool round_lens = shape != 3;
	if (round_lens && r > 1.0) discard;
	// Points of light, seen close up; an even disc farther away.
	vec2 g = p * (round_lens ? 11.0 : 17.0);
	g.x += 0.5 * mod(floor(g.y), 2.0);
	float dots = smoothstep(0.52, 0.22, length(fract(g) - 0.5));
	float close = smoothstep(0.10, 0.03, px) * what.z;
	float glow = face * mix(1.0, 0.35 + 1.5 * dots, close);
	if (shape == 0) glow *= mix(1.0, 0.72, smoothstep(0.55, 1.0, r));
	bool filament = shape <= 2 && bulb[n] > 0.5;
	float ribs = 0.0;
	if (filament) {
		// A bulb in a mirror behind moulded glass: brightest in the middle, warmer than an LED, with the ribs and
		// beads of the lens over it.
		vec2 h = p * vec2(9.0, 15.0);
		ribs = abs(fract(h.x) - 0.5) + abs(fract(h.y) - 0.5);
		c = mix(c, vec3(1.0, 0.62, 0.22), 0.10);
		glow = face * (0.30 + 1.15 * exp(-r * r * 2.2)) * mix(1.0, 0.70 + 0.55 * ribs, smoothstep(0.10, 0.03, px)) * 0.72;
	}
	// Unlit, a lens is a dark tint of its colour behind a clear cover.
	vec3 off = round_lens ? c * 0.05 + 0.006 : vec3(0.012);
	if (filament) off = shape == 0 ? c * mix(0.10 + 0.08 * ribs, 0.02, night) : mix(vec3(0.008), c * 0.16, face);
	if (!round_lens) off += ghost * 0.010;
	ALBEDO = off * (1.0 - 0.6 * on);
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
	if (round_lens) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(-p.x, p.y, 0.0, 0.0)).xyz * 0.35);
	float day = mix(5.2, 2.6, night);
	EMISSION = c * glow * on * day * (round_lens ? 1.0 : 0.55);
	// A lit ball bleaches toward white in its middle, as the eye and a camera see it.
	if (shape == 0) EMISSION += vec3(0.16) * glow * on * smoothstep(0.7, 0.0, r) * (0.6 + 0.4 * c);
}
