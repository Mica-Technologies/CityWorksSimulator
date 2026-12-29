shader_type spatial;
render_mode cull_disabled;
// Dull black sheet, seen from both sides: plates, black doors, the inside of visors.
#include "paint_wear.gdshaderinc"

void fragment() {
	vec4 c = weathered(COLOR);
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
