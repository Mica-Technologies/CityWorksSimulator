shader_type spatial;
// Street-lamp lenses: dull by day, lit after dark.
#include "common.gdshaderinc"
void fragment() {
	ALBEDO = vec3(0.70, 0.69, 0.64);
	ROUGHNESS = 0.4;
	EMISSION = vec3(UV, UV2.x) * vec3(1.0, 0.92, 0.80) * night * 9.0;
}
