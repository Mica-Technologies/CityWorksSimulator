shader_type spatial;
render_mode unshaded, shadows_disabled;
// What a driver reads through the steering wheel: a speedometer to 80 mph with the figure beside it, and how full the
// tank is. All of it is drawn on one flat piece, which lights up by itself.
global uniform float night;
instance uniform float mph = 0.0;
instance uniform float fuel : hint_range(0.0, 1.0) = 1.0;

float line(vec2 p, vec2 a, vec2 b, float w) {
	vec2 d = b - a;
	return smoothstep(w + 0.008, w, length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)));
}

// A dial over 240 degrees: its marks (x), and its needle (y).
vec2 dial(vec2 p, float v, float parts, float fine) {
	float r = length(p);
	float t = atan(p.x, p.y) / 4.18879 + 0.5;
	float on = step(-0.004, t) * step(t, 1.004);
	float big = abs(fract(t * parts + 0.5) - 0.5) / parts * 4.18879 * r;
	float small = abs(fract(t * parts * fine + 0.5) - 0.5) / (parts * fine) * 4.18879 * r;
	float marks = smoothstep(0.016, 0.009, big) * step(0.32, r) * step(r, 0.42) + 0.6 * smoothstep(0.010, 0.005, small) * step(0.37, r) * step(r, 0.42);
	float a = (v - 0.5) * 4.18879;
	return vec2(min(1.0, marks) * on + 0.35 * smoothstep(0.010, 0.004, abs(r - 0.45)), line(p, vec2(0.0), vec2(sin(a), cos(a)) * 0.35, 0.013) + smoothstep(0.06, 0.05, r));
}

float digit(vec2 p, int n) {
	int bits = int[10](63, 6, 91, 79, 102, 109, 125, 7, 127, 111)[n];
	vec2 a = vec2(0.05, 0.1);
	float o = 0.0;
	o += float(bits & 1) * line(p, vec2(-a.x, a.y), a, 0.010);
	o += float((bits >> 1) & 1) * line(p, a, vec2(a.x, 0.0), 0.010);
	o += float((bits >> 2) & 1) * line(p, vec2(a.x, 0.0), vec2(a.x, -a.y), 0.010);
	o += float((bits >> 3) & 1) * line(p, vec2(-a.x, -a.y), vec2(a.x, -a.y), 0.010);
	o += float((bits >> 4) & 1) * line(p, vec2(-a.x, 0.0), -a, 0.010);
	o += float((bits >> 5) & 1) * line(p, vec2(-a.x, a.y), vec2(-a.x, 0.0), 0.010);
	o += float((bits >> 6) & 1) * line(p, vec2(-a.x, 0.0), vec2(a.x, 0.0), 0.010);
	return min(1.0, o);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(3.2, -1.0);
	vec2 s = dial(p + vec2(0.95, 0.0), clamp(mph / 80.0, 0.0, 1.0), 8.0, 2.0);
	vec2 q = p - vec2(0.95, 0.0);
	vec2 f = dial(q, fuel, 4.0, 2.0);
	float low = step(atan(q.x, q.y) / 4.18879 + 0.5, 0.135);
	int n = int(mph + 0.5);
	float say = digit(p - vec2(0.09, 0.06), n % 10) + (n > 9 ? digit(p + vec2(0.09, -0.06), n / 10 % 10) : 0.0);
	// A small pump by the fuel dial's middle.
	vec2 b = abs(q + vec2(0.0, 0.24)) - vec2(0.035, 0.05);
	float pump = step(max(b.x, b.y), 0.0) - step(max(abs(q.x), abs(q.y + 0.215)), 0.018) + line(q, vec2(0.055, -0.28), vec2(0.055, -0.20), 0.006);
	vec3 c = vec3(0.006, 0.007, 0.009);
	c += vec3(0.62, 0.70, 0.74) * s.x + mix(vec3(0.62, 0.70, 0.74), vec3(0.9, 0.06, 0.03), low) * f.x;
	c += vec3(0.95, 0.32, 0.05) * min(1.0, s.y + f.y) + vec3(0.62, 0.80, 0.86) * say + vec3(0.45) * clamp(pump, 0.0, 1.0);
	ALBEDO = c * mix(0.75, 0.16, night);
}
