shader_type spatial;
// Colour from the vertices: uv = red, green; uv2 = blue, roughness (2 + roughness: the instance's
// own colour, drawn as lap siding on walls).
#include "common.gdshaderinc"
uniform bool siding = false;
varying vec3 wp;
varying vec3 wn;
varying vec4 tint;
varying flat float lit;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	tint = COLOR;
	lit = 0.0;
	if (siding) {
		// Lamps are on in some rooms, floor by floor and side by side.
		vec3 o = MODEL_MATRIX[3].xyz;
		lit = step(0.52, hash(o.xz + vec2(floor((wp.y - o.y) / 2.8) * 7.0, floor(wn.x * 1.5 + 0.5) * 3.0 + floor(wn.z * 1.5 + 0.5) * 5.0))) * powered(o.xz);
	}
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
			if (detail > 0.5 && -VERTEX.z < 40.0) NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, -0.22 + 0.9 * smoothstep(0.86, 0.98, t), 0.0, 0.0)).xyz * (1.0 - smoothstep(15.0, 40.0, -VERTEX.z)));
			col *= 1.0 - 0.34 * smoothstep(0.80, 1.0, t) * clamp(1.5 - px * 2.5, 0.0, 1.0);
			col *= 0.92 + 0.12 * texture(noise_tex, vec2(wp.x + wp.z, wp.y) * 0.12).r;
		}
	}
	col *= 0.90 + 0.18 * texture(noise_tex, (wp.xz + wp.y) * 0.21).r;
	if (wn.y > 0.7) wetten(wp.xz, col, rough, 0.6);
	if (snow > 0.0) snowed(wp.xz, wn.y, col, rough);
	ALBEDO = clamp(col * 0.82, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	METALLIC = 0.0;
	if (siding && rough < 0.2 && abs(wn.y) < 0.5) EMISSION = mix(vec3(1.0, 0.66, 0.34), vec3(1.0, 0.85, 0.62), hash(floor(wp.xz / 5.0))) * lit * night * 0.55;
	SPECULAR = rough < 0.2 ? 0.7 : 0.35;
}
