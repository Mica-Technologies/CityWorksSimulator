shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// What lies along a curb: a film of sand and broken leaves, and the wet a sweeper leaves behind it. `state` has the cells: how
// much lies there and how wet it is. UV is the place in that picture, UV2.x how far from the curb it is, in metres.
#include "common.gdshaderinc"

uniform sampler2D state : filter_linear, repeat_disable;
uniform vec3 stuff : source_color = vec3(0.5, 0.45, 0.35);
uniform float high = 0.02;
varying vec3 wp;

void vertex() {
	vec4 s = textureLod(state, UV, 0.0);
	wp = VERTEX;
	// Heaped against the curb, and thin farther out.
	VERTEX.y += high * s.r * exp(-UV2.x * 1.3) + 0.0009 * distance(CAMERA_POSITION_WORLD, VERTEX);
}

void fragment() {
	vec4 s = texture(state, UV);
	float dist = -VERTEX.z;
	float n = texture(noise_tex, wp.xz * 0.6).r * 0.5 + texture(noise_tex, wp.xz * 2.3).g * 0.5;
	float fine = texture(noise_tex, wp.xz * 7.0).g;
	float edge = 1.0 - smoothstep(2.2, 2.9, UV2.x);
	float cover = s.r * edge * 1.35;
	float film = smoothstep(n * 0.95, n * 0.95 + 0.22, cover) * mix(0.55, 0.95, smoothstep(0.3, 1.0, s.r + 6.0 * high));
	float damp = smoothstep(0.05, 0.5, s.g + (fine - 0.5) * 0.12) * edge;
	// No two spots of it are quite the same colour.
	vec3 col = stuff * mix(vec3(0.85, 0.9, 1.0), vec3(1.15, 1.0, 0.8), smoothstep(0.35, 0.65, texture(noise_tex, wp.xz * 1.1).b)) * (0.55 + 0.75 * fine) * mix(1.0, 0.55, max(damp, wet));
	float a = max(film, damp * 0.52);
	if (a < 0.02) discard;
	ALBEDO = mix(vec3(0.012, 0.013, 0.015), col, film / max(a, 0.001));
	ALPHA = a * (1.0 - smoothstep(110.0, 135.0, dist));
	ROUGHNESS = mix(0.95, 0.42, damp * (1.0 - film));
	SPECULAR = mix(0.2, 0.3, damp);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
