shader_type spatial;
// Street-lamp lenses: dull by day, lit after dark.
#include "common.gdshaderinc"
varying float on;
void vertex() { on = powered((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz); }
void fragment() {
	ALBEDO = vec3(0.70, 0.69, 0.64);
	ROUGHNESS = 0.4;
	EMISSION = clamp(vec3(UV, UV2.x), 0.0, 1.0) * vec3(1.0, 0.92, 0.80) * night * on * 9.0;
}
