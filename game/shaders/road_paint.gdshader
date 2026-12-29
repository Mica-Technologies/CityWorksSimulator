shader_type spatial;
render_mode depth_draw_opaque;
// Paint as it leaves the gun. COLOR is its colour, UV.y runs across it, UV2.x is how thick it lies (1 is what it should
// be) and UV2.y how wet it still is. Thin paint shows the stones; wet paint shines and the beads lie loose in it.
#include "common.gdshaderinc"
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.0007 * distance(CAMERA_POSITION_WORLD, wp);
}
void fragment() {
	vec2 p = wp.xz;
	float n = texture(noise_tex, p * 3.1).g * 0.6 + texture(noise_tex, p * 0.9).g * 0.4;
	float edge = 1.0 - smoothstep(0.86, 1.02, abs(UV.y * 2.0 - 1.0) + (n - 0.5) * 0.22);
	float t = UV2.x;
	float keep = smoothstep(n * 0.9 - 0.12, n * 0.9 + 0.16, t) * edge;
	vec3 col = COLOR.rgb * (0.90 + 0.12 * texture(noise_tex, p * 0.5).r);
	float bead = smoothstep(0.70, 0.78, texture(noise_tex, p * 9.0).g);
	col = mix(col, col * 1.12, bead * 0.5);
	float rough = mix(0.62, 0.16, UV2.y);
	wetten(p, col, rough, 0.5);
	vec2 s = stones(p, 0.30) * 0.16 * (1.0 - min(1.0, t) * 0.55);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0, -s.y)), 0.0)).xyz);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	ALPHA = keep * 0.98;
}

#define SENT_BACK 0.6
#include "sheeting.gdshaderinc"
