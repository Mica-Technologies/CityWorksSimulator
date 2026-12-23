shader_type spatial;
render_mode depth_draw_opaque, cull_disabled;
// Thin things along a line in the road: chalk, a crack, a saw cut, a wire in it, and the sealant that closes it. COLOR
// with its alpha, UV.y across, UV2.x roughness, UV2.y the shape: less than 0 a groove, more than 0 a bead.
#include "common.gdshaderinc"
varying vec3 wp;
varying vec3 side;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.0008 * distance(CAMERA_POSITION_WORLD, wp);
	side = NORMAL;
}
void fragment() {
	vec2 p = wp.xz;
	float a = UV.y * 2.0 - 1.0;
	float n = texture(noise_tex, p * 5.0).g;
	vec3 col = COLOR.rgb * (0.75 + 0.5 * n);
	float rough = UV2.x;
	wetten(p, col, rough, 0.4);
	float tilt = a * UV2.y * 1.4;
	vec3 w = normalize(vec3(0.0, 1.0, 0.0) + side * tilt + vec3(stones(p, 0.2).x, 0.0, stones(p, 0.2).y) * 0.12 * rough);
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	ALBEDO = col * (1.0 - 0.5 * max(0.0, -UV2.y) * (1.0 - abs(a)));
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	ALPHA = COLOR.a * (1.0 - smoothstep(0.80, 1.0, abs(a) + (n - 0.5) * 0.35));
}
