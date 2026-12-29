shader_type spatial;
// Bare sheet aluminium, brushed up and down: a soft picture of the sky and the ground, drawn out in upright streaks. What
// it mirrors is the sky, which every setting has.
#include "common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.57, 0.575, 0.58);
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
	ALBEDO = color * (0.82 + 0.16 * streak + 0.10 * stain);
	METALLIC = 1.0;
	ROUGHNESS = 0.30 + 0.10 * streak + 0.12 * stain;
	// No sheet is quite flat: it leans a little back at the top and forward at the foot, and in and out across its width, so
	// that one face has the sky and the ground in it.
	vec3 side = cross(vec3(0.0, 1.0, 0.0), out_);
	vec3 lean = side * ((streak - 0.5) * 0.16 + 0.07 * sin(along * 7.0)) + vec3(0.0, (at.y - 0.75) * 0.22 + (stain - 0.5) * 0.10, 0.0) * length(side);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(lean, 0.0)).xyz);
}
