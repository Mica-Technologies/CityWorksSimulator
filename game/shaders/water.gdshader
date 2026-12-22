shader_type spatial;
#include "common.gdshaderinc"
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	float a = texture(noise_tex, p * 0.021 + vec2(0.0, t * 0.012)).r - texture(noise_tex, p * 0.021 + vec2(0.012, t * 0.012)).r;
	float b = texture(noise_tex, p * 0.13 + vec2(t * 0.02, t * 0.05)).r - texture(noise_tex, p * 0.13 + vec2(0.03 + t * 0.02, t * 0.05)).r;
	vec3 n = normalize(vec3(a * 1.4 + b * 0.8, 1.0, b * 1.1 - a * 0.7));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = vec3(0.022, 0.033, 0.034);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
