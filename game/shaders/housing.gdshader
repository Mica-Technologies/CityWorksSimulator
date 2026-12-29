shader_type spatial;
// The painted housing of a signal in a pale colour. Where the green of a corner's colour is below 1 so much of the paint has
// flaked off, down to dull grey metal. Only a few old signals have any.
uniform vec3 color : source_color = vec3(0.86, 0.56, 0.035);
varying vec3 at;

void vertex() {
	at = VERTEX;
}

float rough(vec3 p) {
	// Heads on a span wire are far from the middle of their mesh, where a sine is no longer exact.
	vec3 i = mod(floor(p), 61.0);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(0.0, 57.0, 113.0, 170.0) + dot(i, vec3(1.0, 57.0, 113.0));
	vec4 lo = fract(sin(a) * 43758.55);
	vec4 hi = fract(sin(a + 1.0) * 43758.55);
	vec4 x = mix(lo, hi, f.x);
	vec2 y = mix(x.xz, x.yw, f.y);
	return mix(y.x, y.y, f.z);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.68;
	float gone = 1.0 - COLOR.g;
	if (gone > 0.01) {
		float n = rough(at * 26.0) * 0.55 + rough(at * 71.0) * 0.30 + rough(at * 160.0) * 0.15;
		// Most of the noise is near its middle.
		float bare = smoothstep(-0.02, 0.02, gone * 0.62 + 0.14 - n);
		ALBEDO = mix(color, vec3(0.40, 0.40, 0.385) * (0.72 + 0.5 * n), bare);
		ROUGHNESS = mix(0.68, 0.85, bare);
	}
}

#include "soft_sun.gdshaderinc"
