shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The leaves and scraps of a dirty curb, each one of many. One is there as long as its cell has more on it than its own
// number says: INSTANCE_CUSTOM is the place in the picture of the cells, that number, and how far it is from the curb.
#include "common.gdshaderinc"

uniform sampler2D state : filter_linear, repeat_disable;
uniform float high = 0.02;

void vertex() {
	float s = textureLod(state, INSTANCE_CUSTOM.xy, 0.0).r;
	float on = step(INSTANCE_CUSTOM.z, s);
	VERTEX *= on;
	// Straight up in the street, whichever way this one is turned.
	vec3 up = inverse(mat3(MODEL_MATRIX)) * vec3(0.0, high * s * exp(-INSTANCE_CUSTOM.w * 1.3), 0.0);
	VERTEX += up;
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(1.0, 0.6, wet);
	ROUGHNESS = mix(0.9, 0.45, wet);
	SPECULAR = 0.25;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
