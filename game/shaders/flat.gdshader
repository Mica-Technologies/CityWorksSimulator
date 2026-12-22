shader_type spatial;
// Colour from the vertices: uv = red, green; uv2 = blue, roughness (2 + roughness: the instance's
// own colour, drawn as lap siding on walls).
#include "common.gdshaderinc"
uniform bool siding = false;
varying vec3 wp;
varying vec3 wn;
varying vec4 tint;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	tint = COLOR;
}
void fragment() {
	vec3 col = vec3(UV, UV2.x);
	float rough = UV2.y;
	if (rough > 1.5) {
		rough -= 2.0;
		col = tint.rgb;
		if (siding && abs(wn.y) < 0.5) {
			float t = fract(wp.y / 0.115);
			float px = fwidth(wp.y / 0.115);
			col *= 1.0 - 0.34 * smoothstep(0.80, 1.0, t) * clamp(1.5 - px * 2.5, 0.0, 1.0);
			col *= 0.92 + 0.12 * texture(noise_tex, vec2(wp.x + wp.z, wp.y) * 0.12).r;
		}
	}
	col *= 0.90 + 0.18 * texture(noise_tex, (wp.xz + wp.y) * 0.21).r;
	if (wn.y > 0.7) wetten(wp.xz, col, rough, 0.6);
	ALBEDO = col * 0.82;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = rough < 0.2 ? 0.7 : 0.35;
}
