shader_type spatial;
render_mode cull_back, depth_draw_opaque;
// A hole in the street, or a manhole: a flat square that looks into a box below it. The walls, the pipe
// across it and the water in it are found by following the view down into the box.

uniform vec2 half_size = vec2(0.8, 1.1);      // metres
uniform float depth = 1.5;
uniform float water = 0.0;                    // how far the water stands below the street, 0 for none
uniform float murk = 0.6;
uniform float pipe_r = 0.12;
uniform float pipe_y = 1.05;                  // how deep the middle of the pipe lies
uniform float crack = 1.0;
uniform float clamp_on = 0.0;
uniform bool meter = false;                   // a water meter sits on the pipe
uniform bool round_ = false;
uniform bool sewer = false;
uniform bool ragged = false;                  // a hole the traffic made, not a saw
uniform bool lid = false;                     // the floor is an iron cover
uniform vec3 floor_color : source_color = vec3(0.0);
uniform vec3 pipe_color : source_color = vec3(0.16, 0.12, 0.10);

varying vec3 at;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 d = normalize(at - eye);
	vec3 p = at;
	if (round_ && length(p.xz) > half_size.x) discard;
	if (ragged && length(p.xz / half_size) > 0.72 + 0.26 * noise(p.xz * 6.0 + 3.0)) discard;
	// To the walls and the floor.
	float t = (-depth - p.y) / min(d.y, -0.001);
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (round_) {
		float a = dot(d.xz, d.xz), b = dot(p.xz, d.xz), c = dot(p.xz, p.xz) - half_size.x * half_size.x;
		float w = (-b + sqrt(max(b * b - a * c, 0.0))) / max(a, 0.00001);
		if (w < t) { t = w; vec3 q = p + d * t; n = vec3(-q.x, 0.0, -q.z) / half_size.x; }
	} else {
		float tx = ((d.x > 0.0 ? half_size.x : -half_size.x) - p.x) / (abs(d.x) < 0.0001 ? 0.0001 : d.x);
		float tz = ((d.z > 0.0 ? half_size.y : -half_size.y) - p.z) / (abs(d.z) < 0.0001 ? 0.0001 : d.z);
		if (tx < t) { t = tx; n = vec3(-sign(d.x), 0.0, 0.0); }
		if (tz < t) { t = tz; n = vec3(0.0, 0.0, -sign(d.z)); }
	}
	vec3 h = p + d * t;
	vec2 uv = n.y > 0.5 ? h.xz : vec2(h.x + h.z, h.y);
	float g = noise(uv * 9.0) * 0.6 + noise(uv * 31.0) * 0.4;
	vec3 col;
	float rough = 0.95, metal = 0.0;
	if (round_ && sewer) {
		// Brick, with a channel along the floor.
		vec2 k = vec2(atan(h.x, h.z) * half_size.x / 0.21, h.y / 0.075);
		k.x += 0.5 * mod(floor(k.y), 2.0);
		float joint = step(0.06, fract(k.x)) * step(0.14, fract(k.y));
		col = mix(vec3(0.16, 0.15, 0.14), vec3(0.17, 0.08, 0.055) * (0.7 + 0.6 * hash(floor(k))), joint) * (0.7 + 0.4 * g);
		if (n.y > 0.5) col = mix(vec3(0.12, 0.115, 0.105), vec3(0.03, 0.028, 0.022), smoothstep(0.17, 0.13, abs(h.x))) * (0.7 + 0.5 * g);
	} else {
		// Pavement, gravel, then earth.
		float y = -h.y;
		col = y < 0.13 ? vec3(0.045) : (y < 0.42 ? vec3(0.24, 0.21, 0.17) * (0.5 + noise(uv * 46.0)) : vec3(0.15, 0.095, 0.055));
		col *= 0.65 + 0.6 * g;
	}
	if (n.y > 0.5 && floor_color.r > 0.0) col = floor_color * (0.6 + 0.8 * g);
	if (lid && n.y > 0.5) {
		vec2 q = fract(h.xz * 14.0) - 0.5;
		col = vec3(0.075, 0.07, 0.066) * (0.7 + 0.9 * step(0.12, min(abs(q.x), abs(q.y))));
		rough = 0.55; metal = 0.6;
	}
	// The pipe along z.
	if (!round_ && pipe_r > 0.001) {
		vec2 o = p.xy - vec2(0.0, -pipe_y), e = d.xy;
		float a = dot(e, e), b = dot(o, e);
		float zc = 0.0;
		for (int pass = 0; pass < 2; pass++) {
			float r = pass == 0 ? pipe_r : pipe_r + 0.022;
			float c = dot(o, o) - r * r, q = b * b - a * c;
			if (q > 0.0) {
				float s = (-b - sqrt(q)) / a;
				vec3 m = p + d * s;
				bool ok = s > 0.0 && s < t && abs(m.z) < half_size.y;
				if (pass == 1) ok = ok && clamp_on > 0.5 && abs(m.z - zc) < 0.19;
				if (ok) {
					t = s; h = m;
					n = normalize(vec3(m.x, m.y + pipe_y, 0.0));
					float z = noise(vec2(m.z * 14.0, atan(n.x, n.y) * 4.0));
					if (pass == 0) {
						col = pipe_color * (0.6 + 0.8 * z);
						float line = abs(m.z - 0.05 * sin(atan(n.x, n.y) * 5.0));
						col = mix(vec3(0.004), col, mix(1.0, smoothstep(0.006, 0.016, line), crack));
						rough = 0.8;
					} else {
						// Stainless steel, with its row of bolts.
						col = vec3(0.55, 0.56, 0.57) * (0.8 + 0.2 * z);
						float bolt = step(length(vec2(fract(m.z * 13.0) - 0.5, n.x * 6.0)), 0.3);
						col = mix(col, vec3(0.2), bolt);
						metal = 0.8; rough = 0.35;
					}
				}
			}
		}
	}
	if (meter) {
		// Two nuts on the pipe, the bronze body, and the register with its face up.
		vec3 o = p + vec3(0.0, pipe_y, 0.0);
		for (int part = 0; part < 2; part++) {
			float r = part == 0 ? 0.078 : 0.060;
			float lo = part == 0 ? -0.075 : 0.055, hi = part == 0 ? 0.055 : 0.098;
			float a = dot(d.xz, d.xz), b = dot(o.xz, d.xz), q = b * b - a * (dot(o.xz, o.xz) - r * r);
			if (q > 0.0) {
				float s = (-b - sqrt(q)) / max(a, 0.00001);
				float y = o.y + d.y * s;
				if (s > 0.0 && s < t && y > lo && y < hi) {
					t = s; h = p + d * s;
					n = normalize(vec3(h.x, 0.0, h.z));
					float z = noise(vec2(atan(n.x, n.z) * 6.0, y * 60.0));
					col = part == 0 ? vec3(0.36, 0.20, 0.065) * (0.6 + 0.6 * z) : vec3(0.02, 0.07, 0.20);
					metal = part == 0 ? 0.6 : 0.0; rough = part == 0 ? 0.5 : 0.4;
				}
			}
			float s = (hi - o.y) / min(d.y, -0.001);
			vec2 f = o.xz + d.xz * s;
			if (s > 0.0 && s < t && length(f) < r) {
				t = s; h = p + d * s;
				n = vec3(0.0, 1.0, 0.0);
				metal = part == 0 ? 0.6 : 0.0; rough = part == 0 ? 0.5 : 0.25;
				col = vec3(0.36, 0.20, 0.065);
				if (part == 1) {
					// Marks round the edge, a window with six wheels of digits, a red hand and the little star that turns at a leak.
					float at_ = atan(f.x, f.y) / 6.2831853;
					float mark = step(abs(fract(at_ * 20.0) - 0.5), 0.10) * step(0.041, length(f)) * step(length(f), 0.048);
					col = length(f) > 0.051 ? vec3(0.02, 0.07, 0.20) : mix(vec3(0.72, 0.72, 0.69), vec3(0.02), mark);
					vec2 w = f - vec2(0.0, 0.015);
					if (abs(w.x) < 0.029 && abs(w.y) < 0.0065) {
						float g = (w.x + 0.029) / 0.058 * 6.0;
						vec2 u = vec2(fract(g) - 0.5, w.y / 0.0065);
						col = vec3(0.012) + vec3(0.6) * step(abs(length(u * vec2(2.6, 1.3)) - 0.75), 0.18);
					}
					vec2 e = vec2(dot(f, vec2(0.8, -0.6)), dot(f, vec2(0.6, 0.8)));
					if (e.x > 0.0 && e.x < 0.040 && abs(e.y) < 0.0011) col = vec3(0.5, 0.02, 0.01);
					if (length(f - vec2(-0.020, -0.016)) < 0.005) col = vec3(0.5, 0.02, 0.01);
				}
			}
		}
	}
	float deep = clamp(-h.y / depth, 0.0, 1.0);
	float dark = mix(1.0, round_ ? 0.12 : 0.34, deep);
	// Water in it.
	if (water > 0.001) {
		float s = (-water - p.y) / min(d.y, -0.001);
		if (s < t && s > 0.0) {
			vec3 m = p + d * s;
			float ripple = noise(m.xz * 7.0 + TIME * 1.4) - noise(m.xz * 9.0 - TIME * 1.1);
			float under = 1.0 - exp(-(t - s) * mix(2.0, 14.0, murk));
			col = mix(col * dark, sewer ? vec3(0.030, 0.028, 0.016) : vec3(0.115, 0.075, 0.042), under);
			dark = 1.0;
			n = normalize(vec3(ripple * 0.28, 1.0, ripple * 0.2));
			rough = 0.06;
			metal = 0.0;
			h = m;
		}
	}
	ALBEDO = col * dark;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
	AO = dark;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
}
