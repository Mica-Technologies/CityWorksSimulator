shader_type spatial;
// A pothole and what is put in it. The road is one solid sheet, so what lies below it is looked for along the line of
// sight (up to 12 cm down), and what stands above it is really raised. depth_tex: R height in metres, G how much of it
// is new asphalt, B how tight it is pressed (or how wet it is, where there is none), A where the hole is.
#include "common.gdshaderinc"
render_mode depth_draw_opaque;
uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform float size = 1.6;
uniform float heat = 0.0;
varying vec3 lp;
varying vec3 eye;

vec4 at(vec2 p) { return textureLod(depth_tex, p / size + 0.5, 0.0); }

void vertex() {
	vec4 d = at(VERTEX.xz);
	VERTEX.y = max(0.0, d.r) + 0.0004 * distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	lp = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize(lp - eye);
	vec3 p = lp;
	vec4 d = at(p.xz);
	if (d.r < -0.001 && v.y < -0.02) {
		// Down the line of sight until it meets the bottom.
		float reach = 0.13 / -v.y;
		vec3 step_ = v * min(reach, 0.9) / 22.0;
		vec3 was = p;
		for (int i = 0; i < 22; i++) {
			vec3 q = p + step_;
			if (q.y < at(q.xz).r) break;
			p = q;
		}
		vec3 a = p;
		vec3 b = p + step_;
		for (int i = 0; i < 5; i++) {
			vec3 m = (a + b) * 0.5;
			if (m.y < at(m.xz).r) b = m; else a = m;
		}
		p = b;
		d = at(p.xz);
	}
	vec3 wp = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec2 q = wp.xz;
	const float NEXT = 0.022;
	float hx = at(p.xz + vec2(NEXT, 0.0)).r - at(p.xz - vec2(NEXT, 0.0)).r;
	float hz = at(p.xz + vec2(0.0, NEXT)).r - at(p.xz - vec2(0.0, NEXT)).r;
	vec2 slope = vec2(hx, hz) / (2.0 * NEXT);
	float round_ = (at(p.xz + vec2(0.07, 0.0)).r + at(p.xz - vec2(0.07, 0.0)).r + at(p.xz + vec2(0.0, 0.07)).r + at(p.xz - vec2(0.0, 0.07)).r) * 0.25;
	float shade = clamp(1.0 - max(0.0, round_ - d.r) * 16.0 - max(0.0, -d.r) * 5.0, 0.22, 1.0);
	float grain = texture(noise_tex, q * 2.3).g;
	float broad = texture(noise_tex, q * 0.31).r;
	// The bed: broken stone and dirt. The broken edge shows the old asphalt in section.
	vec3 bed = mix(vec3(0.115, 0.098, 0.075), vec3(0.20, 0.185, 0.16), smoothstep(0.42, 0.7, grain)) * (0.7 + 0.6 * broad);
	float side = smoothstep(0.5, 1.6, length(slope));
	bed = mix(bed, vec3(0.032) * (0.6 + 0.9 * grain), side);
	bed = mix(bed, vec3(0.008), clamp(d.b, 0.0, 1.0) * (1.0 - d.g) * smoothstep(0.30, 0.55, grain + d.b * 0.4));
	float bed_rough = mix(0.95, 0.22, clamp(d.b, 0.0, 1.0));
	// New asphalt: loose it is a heap of black stones, pressed it is a tight dark skin.
	vec3 mix_ = vec3(0.017, 0.017, 0.018) + vec3(0.030, 0.029, 0.027) * smoothstep(0.58, 0.8, texture(noise_tex, q * 4.1).g);
	mix_ *= mix(0.65 + 0.9 * grain, 0.9 + 0.25 * grain, d.b);
	vec3 col = mix(bed, mix_, d.g) * shade;
	float rough = mix(bed_rough, mix(0.72, 0.58, d.b), d.g);
	slope += stones(q, 0.17) * mix(0.30, mix(1.1, 0.26, d.b), d.g) + lumps(q, 0.5) * mix(0.20, mix(0.5, 0.05, d.b), d.g);
	wetten(q, col, rough, 0.5);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	AO = shade;
	ALPHA = smoothstep(0.25, 0.62, d.a + (grain - 0.5) * 0.35);
}
