shader_type spatial;
// The painted housing of a signal in a pale colour.
uniform vec3 color : source_color = vec3(0.86, 0.56, 0.035);

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.68;
}

#include "soft_sun.gdshaderinc"
