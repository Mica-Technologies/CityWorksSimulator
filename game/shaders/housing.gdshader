shader_type spatial;
// The painted housing of a signal in a pale colour.
#include "paint_wear.gdshaderinc"

void fragment() {
	vec4 c = weathered(COLOR);
	ALBEDO = c.rgb;
	ROUGHNESS = mix(0.68, 0.88, c.a);
}

#include "soft_sun.gdshaderinc"
