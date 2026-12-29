shader_type spatial;
// A push button at a crosswalk with its sign. The colours are in the mesh, written as they look on a screen; alpha is
// how little of a metal it is. UV: x 1 on the small lamp that says a press has been taken, y 1 on the sign's sheeting,
// which throws headlights and street light back.
instance uniform float lamp = 0.0;
varying flat vec4 ink;
varying flat vec2 what;

void vertex() {
	vec3 c = COLOR.rgb;
	ink = vec4(mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))), 1.0 - COLOR.a);
	what = UV;
}

void fragment() {
	ALBEDO = ink.rgb;
	METALLIC = ink.a * 0.75;
	ROUGHNESS = 0.62 - 0.10 * ink.a;
	EMISSION = ink.rgb * 0.06 * what.y + vec3(1.25, 0.0, 0.02) * what.x * lamp;
}

#include "soft_sun.gdshaderinc"
