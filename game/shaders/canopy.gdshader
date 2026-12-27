shader_type spatial;
#include "common.gdshaderinc"
uniform float dry = 0.0;      // desert trees: uv.y is how much of straw and trunk is in the color
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	float n = texture(noise_tex, (wp.xz + wp.y * 0.7) * 0.11).r;
	vec3 col = mix(vec3(0.045, 0.085, 0.024), vec3(0.095, 0.145, 0.040), n) * UV.x * 0.85;
	if (dry > 0.0) col = mix(mix(vec3(0.075, 0.092, 0.040), vec3(0.120, 0.130, 0.062), n), vec3(0.150, 0.115, 0.075), clamp(UV.y, 0.0, 1.0)) * UV.x * 0.9;
	float rough = 1.0;
	if (snow > 0.0) snowed(wp.xz, 0.60, col, rough);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.05;
}
