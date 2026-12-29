shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The LEDs in the border of a sign. Each is a point from which the shader spreads a small square toward its corner in UV. Unlit it is as large as
// it is. Lit it has a glare round it, as such a small strong light has for the eye, and from farther off it never gets smaller than
// a pixel or two: a driver sees the light long before the thing it comes from.
#include "common.gdshaderinc"
uniform float size = 0.0032;
instance uniform float on = 0.0;
varying float core;            // how much of the square is the light itself

void vertex() {
	float far = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	// Half a pixel at that distance, m.
	float px = far / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float dot_ = min(max(size * mix(1.0, 3.0, on), px * mix(0.7, 1.7, on)), 0.045);
	float glare = min(max(mix(0.034, 0.032, night), px * mix(3.2, 4.2, night)), 0.085) * (1.0 + 0.6 * mist * night);
	float r = max(dot_, glare * on);
	core = dot_ / r;
	VERTEX.xy += UV * r;
}

void fragment() {
	float r = length(UV);
	if (r > 1.0) discard;
	float in_ = 1.0 - smoothstep(core * 0.7, core, r);
	float glare = pow(1.0 - r, 2.0) * on * mix(0.85, 0.42, night);
	ROUGHNESS = 0.35;
	SPECULAR = 0.4 * in_;
	ALBEDO = (COLOR.rgb * 0.10 + 0.01) * in_;
	// By day it has to stand out against white sheeting in the sun. By night less is enough: any more, and nobody could read the sign.
	vec3 hot = mix(COLOR.rgb, vec3(1.0), 0.22);
	EMISSION = on * mix(COLOR.rgb * mix(1.0, 1.3, night), hot * mix(3.2, 3.4, night), in_);
	ALPHA = max(in_, glare);
}
