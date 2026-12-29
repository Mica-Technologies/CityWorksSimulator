shader_type spatial;
// Cut granite and boulders by the river: uv = red, green; uv2 = blue, roughness (2 + roughness: the instance's own color).
// Mottled, streaked where water runs down it, dark and green where the river reaches.
#include "common.gdshaderinc"
uniform float river_level = 40.0;
varying vec3 wp;
varying vec3 wn;
varying vec4 tint;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = COLOR;
}
void fragment() {
	bool own = UV2.y > 1.5;
	vec3 col = own ? tint.rgb : vec3(UV, UV2.x);
	float rough = own ? UV2.y - 2.0 : UV2.y;
	float up = abs(wn.y);
	vec2 q = up > 0.72 ? wp.xz : vec2(wp.x * 0.62 + wp.z * 0.79 + (own ? wp.y * 0.3 : 0.0), wp.y);
	float dist = -VERTEX.z;
	float grain = texture(noise_tex, q * 2.3).g;
	float blot = texture(noise_tex, q * 0.19).r;
	col *= 0.62 + 0.42 * blot + 0.42 * mix(0.5, grain, 1.0 - smoothstep(12.0, 70.0, dist));
	if (up < 0.6 && !own) col *= 0.80 + 0.34 * texture(noise_tex, vec2(q.x * 0.55, q.y * 0.045)).r;
	// Walked on, or a coping in the sun: not as pale as a fresh cut.
	if (up > 0.72 && !own) col *= 0.82;
	// Lichen and moss.
	float moss = smoothstep(0.56, 0.74, texture(noise_tex, q * 0.37 + 0.21).r) * (0.35 + 0.4 * step(0.0, wn.y));
	col = mix(col, vec3(0.060, 0.072, 0.034), moss * 0.55);
	float reach = smoothstep(1.15, 0.25, wp.y - river_level + (blot - 0.5) * 0.9);
	col = mix(col, vec3(0.030, 0.034, 0.022) * (0.6 + 0.8 * grain), reach * 0.8);
	rough = mix(rough, 0.45, reach * 0.7);
	if (detail > 0.5 && dist < 45.0) {
		vec2 s = (stones(q, own ? 0.8 : 0.55) * 0.42 + lumps(q, 1.9) * 0.22) * (1.0 - smoothstep(14.0, 45.0, dist));
		vec3 bend = up > 0.72 ? vec3(s.x, 0.0, s.y) : vec3(s.x * wn.z, s.y, -s.x * wn.x);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bend, 0.0)).xyz * (own ? 0.8 : 0.3));
	}
	wetten(wp.xz, col, rough, up > 0.7 ? 0.8 : 0.35);
	if (snow > 0.0) snowed(wp.xz, wn.y, col, rough);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	SPECULAR = 0.35;
}
