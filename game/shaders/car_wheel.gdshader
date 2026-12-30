shader_type spatial;
// The wheels of a vehicle, all of them in one surface of its body. They turn about their hubs here, so that they cost no
// node and no draw. UV is where a corner stands from its hub, up and back, and UV2.x how far to the right. UV2.y is what
// it is made of, 32 more on a wheel that steers, and its radius after the point:
//   0 tire  1 bright rim  2 steel  3 dark  4 black steel  5 a hole in a rim  6 a hole in black steel
//   8 and more: a face whose spokes are drawn here, see STYLE
#include "car.gdshaderinc"
global uniform float detail;
// How many spokes, half how wide one is, half the gap between a pair (or -1: round holes instead), how bright.
const vec4 STYLE[5] = vec4[5](
	vec4(5.0, 0.045, 0.082, 0.46),       // five pairs
	vec4(6.0, 0.085, 0.0, 0.42),         // six broad ones
	vec4(8.0, 0.058, 0.0, 0.30),         // eight, darker
	vec4(9.0, 0.050, -1.0, 0.40),        // a plain cover with holes round it
	vec4(7.0, 0.052, 0.0, 0.44));        // seven thin ones
varying vec3 at;                 // from the hub, in radii, as the wheel is made
varying flat float part;
varying flat float fast;
varying flat vec3 ax;            // the wheel's own directions, as the eye has them
varying flat vec3 ay;
varying flat vec3 az;
varying flat vec2 come;          // cosine and sine of how far it has come round

void vertex() {
	float code = floor(UV2.y);
	float r = fract(UV2.y);
	bool front = code > 31.5;
	part = front ? code - 32.0 : code;
	fast = too_fast(COLOR.a);
	vec3 off = vec3(UV2.x, UV);
	// Forward is -Z: the top of a wheel goes there.
	float a = -TAU * (front ? rolled(COLOR.a) : rolled_back(COLOR.a, INSTANCE_CUSTOM));
	float t = front ? steered(INSTANCE_CUSTOM) : 0.0;
	come = vec2(cos(a), sin(a));
	mat3 roll = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, come.x, come.y), vec3(0.0, -come.y, come.x));
	mat3 yaw = mat3(vec3(cos(t), 0.0, -sin(t)), vec3(0.0, 1.0, 0.0), vec3(sin(t), 0.0, cos(t)));
	mat3 m = yaw * roll;
	vec3 now = m * off;
	VERTEX += now - off;
	NORMAL = m * NORMAL;
	at = off / max(r, 0.01);
	ax = normalize(MODELVIEW_NORMAL_MATRIX * m[0]);
	ay = normalize(MODELVIEW_NORMAL_MATRIX * m[1]);
	az = normalize(MODELVIEW_NORMAL_MATRIX * m[2]);
}

// How much of the face is there at a place on it. `soft` is the width of a pixel; `lean` gets which way its edge falls.
float face(vec2 p, vec4 s, float soft, out vec2 lean) {
	float q = max(length(p), 0.001);
	float a = atan(p.y, p.x);
	float pitch = TAU / s.x;
	float b = (fract(a / pitch) - 0.5) * pitch;
	float d;
	float mean;
	if (s.z < 0.0) {
		vec2 h = vec2(q * cos(b) - 0.47, q * sin(b));
		d = s.y - length(h);
		mean = 1.0 - s.x * sqrt(max(s.y * s.y - (q - 0.47) * (q - 0.47), 0.0)) * 2.0 / (TAU * 0.47);
		lean = vec2(0.0);
	} else {
		float w = s.y * (1.25 - 0.6 * q);
		float x = q * sin(b);
		d = abs(abs(x) - s.z) - w;
		mean = min(1.0, s.x * (s.z > 0.0 ? 4.0 : 2.0) * w / (TAU * q));
		float side = sign(x) * (s.z > 0.0 ? sign(abs(x) - s.z) : 1.0);
		lean = vec2(-sin(a - b), cos(a - b)) * side * smoothstep(-0.022, -0.004, d) * step(q, 0.60) * step(0.20, q);
	}
	float m = mix(1.0 - smoothstep(-soft, soft, d), mean, fast);
	lean *= 1.0 - fast;
	// The middle and the rim are whole.
	return max(m, max(1.0 - smoothstep(0.17 - soft, 0.17 + soft, q), smoothstep(0.60 - soft, 0.60 + soft, q)));
}

void fragment() {
	int k = int(part + 0.5);
	vec2 p = at.zy;
	float q = length(p);
	vec3 col = vec3(0.028);
	ROUGHNESS = 0.7;
	SPECULAR = 0.4;
	if (k == 0) {
		float px = fwidth(at.x) + fwidth(q);
		float sharp = 1.0 - smoothstep(0.012, 0.05, px);
		// The tread is worn gray, with grooves round it. The wall is black, with a rib or two and raised letters.
		float tread = smoothstep(0.955, 0.985, q);
		float groove = smoothstep(0.30, 0.42, abs(fract(at.x / 0.11) - 0.5)) * sharp;
		float rib = (1.0 - smoothstep(0.006, 0.012, abs(q - 0.90))) + (1.0 - smoothstep(0.006, 0.012, abs(q - 0.745)));
		float turn = atan(p.y, p.x) / TAU + 0.5;
		float word = step(abs(q - 0.825), 0.026) * step(fract(turn * 2.0), 0.24) * step(0.35, fract(turn * 52.0)) * sharp * (1.0 - fast);
		col = mix(vec3(0.021, 0.021, 0.022) + 0.012 * clamp(rib * sharp + word, 0.0, 1.0), vec3(0.040, 0.039, 0.037) * (1.0 - 0.7 * groove), tread);
		ROUGHNESS = mix(0.82, 0.96, tread);
		SPECULAR = 0.25;
	} else if (k == 1) {
		// What the holes in it take away shows as a darker band when they go too fast to be seen.
		col = vec3(0.50, 0.51, 0.53) * (1.0 - 0.3 * fast * (1.0 - smoothstep(0.05, 0.09, abs(q - 0.45))));
		ROUGHNESS = 0.36;
		METALLIC = 0.7;
	} else if (k == 2) {
		col = vec3(0.46, 0.475, 0.485);
		ROUGHNESS = 0.45;
		METALLIC = 0.5;
	} else if (k == 4) {
		col = vec3(0.024, 0.026, 0.030);
		ROUGHNESS = 0.5;
	} else if (k == 5) {
		col = mix(vec3(0.012), vec3(0.33, 0.335, 0.345), fast);
		METALLIC = 0.6 * fast;
	} else if (k == 6) {
		col = mix(vec3(0.003), vec3(0.016, 0.017, 0.020), fast);
	} else if (k >= 8) {
		vec4 s = STYLE[clamp(k - 8, 0, 4)];
		float px = fwidth(p.x) + fwidth(p.y);
		vec2 lean;
		float m = face(p, s, max(px * 0.6, 0.004), lean);
		// Behind it, as far in as a hand is wide: the brake, which one sees between the spokes.
		vec3 v = vec3(dot(VIEW, ax), dot(VIEW, ay), dot(VIEW, az));
		vec2 slide = v.zy / max(abs(v.x), 0.30);
		vec2 p2 = p - slide * 0.24;
		float q2 = length(p2);
		// (turned back, for what does not go round)
		vec2 c = vec2(p2.x * come.x + p2.y * come.y, p2.y * come.x - p2.x * come.y);
		vec3 deep = vec3(0.020) * (1.0 - smoothstep(0.55, 0.72, q2) * 0.6);
		float disc = smoothstep(0.24, 0.26, q2) * (1.0 - smoothstep(0.50, 0.52, q2));
		deep = mix(deep, vec3(0.17, 0.17, 0.175), disc);
		float grips = step(abs(q2 - 0.44), 0.11) * step(0.80, c.x / max(q2, 0.01));
		deep = mix(deep, vec3(0.05, 0.048, 0.045), grips);
		if (detail > 0.5 && px < 0.05) {
			vec2 none;
			deep *= 1.0 - 0.85 * face(p - slide * 0.09, s, 0.02, none) * (1.0 - fast);     // the sides of the spokes
		}
		// Dust from the brakes gathers toward the middle, and round the nuts.
		vec3 metal = vec3(s.w, s.w * 1.01, s.w * 1.03) * mix(0.72, 1.0, smoothstep(0.15, 0.55, q));
		float five = (fract(atan(p.y, p.x) / TAU * 5.0) - 0.5) * TAU / 5.0;
		float n = 1.0 - smoothstep(0.016, 0.024, length(vec2(q * cos(five) - 0.115, q * sin(five))));
		metal *= 1.0 - 0.7 * n * (1.0 - fast) * (1.0 - smoothstep(0.02, 0.06, px));
		col = mix(deep, metal, m);
		ROUGHNESS = mix(0.75, 0.34, m);
		METALLIC = 0.72 * m;
		NORMAL = normalize(NORMAL + (az * lean.x + ay * lean.y) * 0.9 * m * (1.0 - smoothstep(0.02, 0.08, px)));
	}
	ALBEDO = col;
}
