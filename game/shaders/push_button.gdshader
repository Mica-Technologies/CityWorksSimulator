shader_type spatial;
// A push button at a crosswalk with its sign. The colours are in the mesh, written as they look on a screen; alpha is
// how little of a metal it is. UV: x 1 on the small lamp that says a press has been taken, y 1 on the face of the sign,
// which is in the picture at UV2. That is sheeting and throws light back as all signs do. `age` is how weathered it is.
instance uniform float lamp = 0.0;
instance uniform float age = 0.3;
uniform sampler2D face : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
varying flat vec4 ink;
varying flat vec2 what;
varying vec3 spot;

void vertex() {
	vec3 c = COLOR.rgb;
	ink = vec4(mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))), 1.0 - COLOR.a);
	what = UV;
	// No two weather alike.
	spot = VERTEX + fract(NODE_POSITION_WORLD.xzx * 0.37) * 5.0;
}

float speck(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + 1.0, vec2(12.99, 78.23)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	vec3 col = ink.rgb;
	if (what.y > 0.5) {
		col = texture(face, UV2).rgb;
		// The sun has taken some of the ink, and the white has yellowed.
		col = mix(col, vec3(0.42, 0.40, 0.35), 0.09 * age) * mix(vec3(1.0), vec3(0.96, 0.92, 0.82), age);
		// Dust in patches, runs where the rain came down, and small chips.
		float patches = smoothstep(0.45, 0.9, 0.65 * speck(spot.xy * 17.0) + 0.35 * speck(spot.xy * 63.0));
		float runs = smoothstep(0.55, 0.95, speck(vec2(spot.x * 130.0, spot.y * 5.0)));
		col = mix(col, vec3(0.17, 0.14, 0.10), age * (0.30 * patches + 0.20 * runs));
		col = mix(col, vec3(0.36), step(0.955, speck(spot.xy * 210.0)) * smoothstep(0.35, 0.9, age));
	}
	ALBEDO = col;
	METALLIC = ink.a * 0.75;
	ROUGHNESS = 0.62 - 0.10 * ink.a;
	EMISSION = vec3(1.25, 0.0, 0.02) * what.x * lamp;
}

#define OWN_LIGHT
#include "soft_sun.gdshaderinc"
#define SUN(light) softened(light, true)
#define SENT_BACK (2.2 * what.y)
#define GLOSS (1.0 - what.y)
#include "sheeting.gdshaderinc"
