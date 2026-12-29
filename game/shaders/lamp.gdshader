shader_type spatial;
// Street-lamp lenses: dull by day, lit after dark. The instance's color is the light's own, and its alpha
// how it burns: 0 dark, 1 at night, 2 by day as well, 3 going out and coming back.
#include "common.gdshaderinc"
global uniform float grid_time;
uniform bool by_place = false;  // no light of the power company's: it burns while there is power where it stands
varying flat vec4 burn;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float u = fract(grid_time / 21.0 + fract(abs(o.x * 0.37 + o.z * 0.61)));
	float a = COLOR.a;
	burn.rgb = COLOR.rgb;
	burn.a = a < 0.5 ? 0.0 : (a < 1.5 ? night : (a < 2.5 ? max(night, 0.8) : night * smoothstep(0.30, 0.62, u) * (1.0 - smoothstep(0.93, 0.95, u))));
	// A sodium lamp comes on dim and pink at dusk, and takes minutes to turn amber.
	if (a > 0.5 && a < 1.5 && COLOR.g < COLOR.r * 0.75) burn.rgb = mix(COLOR.r * vec3(0.42, 0.24, 0.20), COLOR.rgb, smoothstep(0.15, 0.7, night));
	if (by_place) burn.a *= powered((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);
}
void fragment() {
	ALBEDO = vec3(0.70, 0.69, 0.64);
	ROUGHNESS = 0.4;
	EMISSION = burn.rgb * burn.a * 9.0 * (1.0 + 2.0 * mist);
}
