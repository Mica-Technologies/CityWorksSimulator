shader_type spatial;
// The same in black, which takes the sun like anything else.
#include "paint_wear.gdshaderinc"

void fragment() {
	vec4 c = weathered(COLOR);
	ALBEDO = c.rgb;
	ROUGHNESS = mix(0.60, 0.88, c.a);
	SPECULAR = 0.4;
}
