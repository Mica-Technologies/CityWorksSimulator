shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Snow on a street. `state` holds the street's cells: loose snow, packed snow, ice and what was spread, and at its two
// outer edges how high the banks are. UV is the place in that picture, UV2.x how much of a bank there is here,
// UV2.y whether cars drive here, and COLOR.r which bank.
#include "common.gdshaderinc"

uniform sampler2D state : filter_linear, repeat_disable;
uniform vec2 cells = vec2(5.0, 1.0);
varying vec3 wp;
varying float bank;

vec4 cell(vec2 uv) { return textureLod(state, uv / cells, 0.0); }

void vertex() {
	vec4 s = cell(UV);
	float high = cell(vec2(COLOR.r < 0.5 ? 0.5 : cells.x - 0.5, UV.y)).r * 1.2;
	bank = UV2.x * high * step(0.01, UV2.x);
	float deep = (s.r * 12.0 + s.g * 2.0) * 0.0254;
	wp = VERTEX;
	VERTEX.y += max(deep, bank) + 0.0011 * distance(CAMERA_POSITION_WORLD, VERTEX);
}

void fragment() {
	vec4 s = cell(UV);
	vec2 p = wp.xz;
	float dist = -VERTEX.z;
	float n = texture(noise_tex, p * 0.35).r * 0.55 + texture(noise_tex, p * 1.6).g * 0.45;
	float fine = texture(noise_tex, p * 5.0).g;
	float loose = s.r * 12.0;
	float pack = s.g * 2.0;
	float t = fract(UV.x);
	// Two tracks in a lane, a car's width apart, where the road shows first.
	float track = UV2.y * (smoothstep(0.17, 0.06, abs(t - 0.26)) + smoothstep(0.17, 0.06, abs(t - 0.74)));
	float driven = clamp(pack * 2.5 + 0.35 * step(0.02, loose), 0.0, 1.0) * track;
	float cover = clamp(loose * 2.2 * (1.0 - 0.85 * driven) + pack * 6.0 * (1.0 - 0.55 * track), 0.0, 1.6);
	float white = max(step(n * 0.95 + 0.04, cover), step(0.03 + 0.05 * n, bank));
	float glass = step(n * 1.05 + 0.03, s.b);
	float salted = step(0.90 - 0.35 * s.a, fine) * step(0.02, s.a) * (1.0 - smoothstep(12.0, 40.0, dist));
	if (white < 0.5 && glass < 0.5 && salted < 0.5) discard;
	vec3 col;
	float rough;
	vec2 g = vec2(0.0);
	if (white > 0.5) {
		// Fresh snow is white and a little blue; what cars have pressed is gray.
		float dirty = clamp(driven * 0.8 + pack * 0.5 * UV2.y, 0.0, 1.0) * step(bank, 0.05);
		col = mix(vec3(0.78, 0.81, 0.86), vec3(0.42, 0.42, 0.43), dirty) * (0.90 + 0.16 * n);
		col = mix(col, vec3(0.50, 0.49, 0.47), clamp(bank * 1.2, 0.0, 1.0) * 0.45 * smoothstep(0.45, 0.75, n));
		rough = mix(0.92, 0.55, dirty);
		g = (lumps(p, 1.1) * 0.35 + stones(p, 0.5) * 0.10) * (1.0 - smoothstep(20.0, 70.0, dist)) * clamp(loose + bank * 6.0, 0.15, 1.0);
	} else if (glass > 0.5) {
		// Clear ice: the road, darker, with the sky in it.
		col = vec3(0.060, 0.064, 0.070) * (0.8 + 0.4 * fine);
		rough = 0.06;
	} else {
		col = vec3(0.62, 0.60, 0.55);
		rough = 0.8;
	}
	// Which way the triangles wind depends on the street: what lies on it always looks up.
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x, 1.0, -g.y)), 0.0)).xyz);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
