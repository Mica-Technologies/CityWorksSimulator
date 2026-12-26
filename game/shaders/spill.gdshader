shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Something that ran out on the road, and the granules that soak it up. UV2.x is 1 in the middle of it and 0 at its edge.
// `dirt` is how much of it is covered with granules, and from 1 to 2 how far they have soaked it up; `burn` how much of all that has been taken up again.
#include "common.gdshaderinc"
instance uniform float dirt = 0.0;
instance uniform float burn = 0.0;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wp.xz;
	float full = clamp(dirt - 1.0, 0.0, 1.0);
	float laid = min(dirt, 1.0);
	float n = texture(noise_tex, p * 0.5).r * 0.6 + texture(noise_tex, p * 1.9).g * 0.4;
	float fine = texture(noise_tex, p * 9.0).g;
	float pool = smoothstep(0.30, 0.42, UV2.x + (n - 0.5) * 0.7);
	float grit = smoothstep(1.02 - laid * 1.1, 1.10 - laid * 1.1, fine * 0.5 + UV2.x * 0.5) * smoothstep(0.12, 0.25, UV2.x + (n - 0.5) * 0.5) * step(0.01, dirt);
	float gone = smoothstep(burn * 1.25 - 0.2, burn * 1.25 - 0.05, n * 0.6 + fine * 0.4);
	// A dull stain stays behind for a while.
	float stain = pool * 0.35;
	float a = max(max(pool * 0.92, grit) * gone, stain);
	if (a < 0.02) discard;
	vec3 oil = vec3(0.010, 0.009, 0.010) + 0.03 * (0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + n * 22.0)) * (1.0 - laid);
	vec3 sand = mix(vec3(0.46, 0.38, 0.27), vec3(0.22, 0.17, 0.12), pool * 0.25) * mix(1.0, 0.38, full * pool) * (0.6 + 0.7 * fine);
	ALBEDO = mix(oil, sand, grit * gone);
	ALPHA = a;
	ROUGHNESS = mix(0.95, mix(0.12, 0.95, grit), gone);
	SPECULAR = mix(0.6, 0.15, grit);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
