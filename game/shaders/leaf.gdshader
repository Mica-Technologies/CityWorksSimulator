shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Leaf cards: a cluster of leaves cut from noise, swaying. uv2 = shade, green * 3 (negative: pine).
#include "common.gdshaderinc"
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform sampler2D pine_tex : source_color, filter_linear_mipmap;
uniform float dry = 0.0;      // plants of the desert are gray and yellow green
varying vec4 tint;
varying flat float for_shadow;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.27) + 0.5 * sin(TIME * 3.1 + w.x * 1.7 + w.y);
	VERTEX.xz += s * 0.012 * max(VERTEX.y - 1.0, 0.0) * 0.35;
	tint = COLOR;
	for_shadow = IN_SHADOW_PASS ? 1.0 : 0.0;
}
void fragment() {
	bool pine = UV2.y < 0.0;
	vec4 t = pine ? texture(pine_tex, UV) : texture(leaf_tex, UV);
	// Trees of the desert have small leaflets: close by, each leaf of the card is cut into some.
	if (dry > 0.0 && !pine && for_shadow < 0.5) {
		float near = 1.0 - smoothstep(3.0, 9.0, -VERTEX.z);
		if (near > 0.0) { vec4 small = texture(leaf_tex, UV * 3.0); t = mix(t, vec4(mix(t.rgb, small.rgb, 0.7), min(t.a, small.a * 1.25)), near); }
	}
	float g = abs(UV2.y) / 3.0;
	vec3 col = pine ? vec3(0.030, 0.062, 0.028) : vec3(g * 0.55, g, g * 0.24);
	if (dry > 0.0 && !pine) col = vec3(g * 0.62, g * 0.68, g * 0.30);
	col *= UV2.x * tint.rgb * (0.55 + 0.9 * t.r);
	col *= 0.62;
	// Some leaves turn their pale side; the whole crown is not one green.
	if (dry < 0.5) col = mix(col, col.grb * vec3(0.95, 1.05, 0.9), pine ? 0.0 : 0.10);
	if (snow > 0.0) col = mix(col, vec3(0.72, 0.75, 0.80), snow * smoothstep(0.35, 0.75, t.g) * 0.75);
	ALBEDO = clamp(col, 0.0, 1.0);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	// Right before the eye one leaf would hide a street: there they give way, the nearest first.
	if (for_shadow < 0.5) ALPHA *= smoothstep(0.35, 1.3, -VERTEX.z);
	if (for_shadow > 0.5) {
		// Single leaves are smaller than what a shadow is made of, and came out as specks on the bark and the lawn.
		// Their clumps throw it instead: at this size and threshold they cover the same share of the card.
		ALPHA = pine ? textureLod(pine_tex, UV, 3.0).a : textureLod(leaf_tex, UV, 3.0).a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	BACKLIGHT = col * vec3(1.15, 1.25, 0.5);
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + (detail > 0.5 ? vec3(t.r - 0.5, t.g * 0.7 - 0.3, 0.0) * 0.9 : vec3(0.0)));
}
