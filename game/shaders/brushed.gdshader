shader_type spatial;
// Bare sheet aluminium, brushed up and down: a soft picture of the sky and the ground, drawn out in upright streaks. What
// it mirrors is the sky, which every setting has.
#include "common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.86, 0.87, 0.88);
varying vec3 at;
varying vec3 out_;

void vertex() {
	at = VERTEX;
	out_ = NORMAL;
}

void fragment() {
	float along = at.x + at.z;
	float streak = texture(noise_tex, vec2(along * 2.3, at.y * 0.07)).g;
	float stain = texture(noise_tex, vec2(along * 0.6, at.y * 0.4)).r;
	ALBEDO = color * (0.86 + 0.10 * streak + 0.10 * stain);
	METALLIC = 0.85;
	ROUGHNESS = 0.36 + 0.10 * streak + 0.10 * stain;
	vec3 side = cross(vec3(0.0, 1.0, 0.0), out_);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(side, 0.0)).xyz * (streak - 0.5) * 0.14);
}
