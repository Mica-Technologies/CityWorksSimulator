shader_type spatial;
// Signal lenses. UV is the place on the lens, -1 to 1. CUSTOM0: r shape (0 ball, 1 left arrow,
// 2 right arrow, 3 hand, 4 walking person, 5 countdown), g which lamp of the site, b build
// (0 even, 1 visible points). COLOR is the lit colour.
render_mode cull_disabled;
#include "common.gdshaderinc"
uniform float lit[160];
uniform float digits[160];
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
float hand(vec2 p) {
	float d = seg(p, vec2(-0.05, -0.55), vec2(0.03, -0.10), 0.27);
	d = min(d, seg(p, vec2(-0.27, 0.0), vec2(-0.37, 0.52), 0.075));
	d = min(d, seg(p, vec2(-0.09, 0.1), vec2(-0.12, 0.72), 0.08));
	d = min(d, seg(p, vec2(0.10, 0.1), vec2(0.13, 0.68), 0.08));
	d = min(d, seg(p, vec2(0.26, 0.0), vec2(0.36, 0.46), 0.07));
	d = min(d, seg(p, vec2(-0.22, -0.35), vec2(-0.58, -0.02), 0.08));
	return d;
}
float walker(vec2 p) {
	float d = length(p - vec2(0.02, 0.70)) - 0.135;
	d = min(d, seg(p, vec2(0.02, 0.38), vec2(0.0, -0.05), 0.13));
	d = min(d, seg(p, vec2(-0.02, -0.08), vec2(-0.20, -0.42), 0.075));
	d = min(d, seg(p, vec2(-0.20, -0.42), vec2(-0.12, -0.82), 0.065));
	d = min(d, seg(p, vec2(0.02, -0.08), vec2(0.22, -0.40), 0.075));
	d = min(d, seg(p, vec2(0.22, -0.40), vec2(0.40, -0.78), 0.065));
	d = min(d, seg(p, vec2(0.02, 0.42), vec2(-0.32, 0.12), 0.055));
	d = min(d, seg(p, vec2(-0.32, 0.12), vec2(-0.44, -0.10), 0.05));
	d = min(d, seg(p, vec2(0.05, 0.42), vec2(0.30, 0.16), 0.055));
	d = min(d, seg(p, vec2(0.30, 0.16), vec2(0.42, 0.24), 0.05));
	return d;
}
float digit(vec2 p, int n) {
	int m = int[10](119, 18, 93, 91, 58, 107, 111, 82, 127, 123)[clamp(n, 0, 9)];
	float d = 9.0;
	float w = 0.052;
	if ((m & 64) != 0) d = min(d, seg(p, vec2(-0.2, 0.62), vec2(0.2, 0.62), w));
	if ((m & 32) != 0) d = min(d, seg(p, vec2(-0.27, 0.54), vec2(-0.27, 0.08), w));
	if ((m & 16) != 0) d = min(d, seg(p, vec2(0.27, 0.54), vec2(0.27, 0.08), w));
	if ((m & 8) != 0) d = min(d, seg(p, vec2(-0.2, 0.0), vec2(0.2, 0.0), w));
	if ((m & 4) != 0) d = min(d, seg(p, vec2(-0.27, -0.08), vec2(-0.27, -0.54), w));
	if ((m & 2) != 0) d = min(d, seg(p, vec2(0.27, -0.08), vec2(0.27, -0.54), w));
	if ((m & 1) != 0) d = min(d, seg(p, vec2(-0.2, -0.62), vec2(0.2, -0.62), w));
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
	else if (shape == 3) d = hand(p);
	else if (shape == 4) d = walker(p);
	else if (shape == 5) {
		int v = int(digits[n] + 0.5);
		on = digits[n] >= 0.0 ? 1.0 : 0.0;
		d = digit(p - vec2(0.42, 0.0), v % 10);
		if (v >= 10) d = min(d, digit(p + vec2(0.42, 0.0), v / 10));
	}
	float face = clamp(0.5 - d / px, 0.0, 1.0);
	bool round_lens = shape <= 2;
	if (round_lens && r > 1.0) discard;
	// Points of light, seen close up; an even disc farther away.
	vec2 g = p * 11.0;
	g.x += 0.5 * mod(floor(g.y), 2.0);
	float dots = smoothstep(0.52, 0.22, length(fract(g) - 0.5));
	float close = smoothstep(0.10, 0.03, px) * what.z;
	float glow = face * mix(1.0, 0.35 + 1.5 * dots, close);
	if (shape == 0) glow *= mix(1.0, 0.72, smoothstep(0.55, 1.0, r));
	vec3 c = COLOR.rgb;
	// Unlit, a lens is a dark tint of its colour behind a clear cover.
	vec3 off = round_lens ? c * 0.05 + 0.006 : vec3(0.012);
	if (!round_lens) off += face * 0.012;
	ALBEDO = off * (1.0 - 0.6 * on);
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
	if (round_lens) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(-p.x, p.y, 0.0, 0.0)).xyz * 0.35);
	float day = mix(5.2, 2.6, night);
	EMISSION = c * glow * on * day * (round_lens ? 1.0 : 0.55);
	// A lit ball bleaches toward white in its middle, as the eye and a camera see it.
	if (shape == 0) EMISSION += vec3(0.16) * glow * on * smoothstep(0.7, 0.0, r) * (0.6 + 0.4 * c);
}
