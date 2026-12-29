shader_type spatial;
// Yellow sheeting that throws light back to where it came from. By day, and under a street light, it is a dull yellow like
// other paint. For whoever looks along his own headlights or torch at night it lights up, and for nobody else.
uniform vec3 color : source_color = vec3(0.78, 0.49, 0.03);

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}

#define OWN_LIGHT
#include "soft_sun.gdshaderinc"

void light() {
	vec3 come = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += softened(come, LIGHT_IS_DIRECTIONAL);
	// Four degrees off it is over, and at one it is full. A street light is never that near to the eye.
	if (!LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += min(come * 60.0, vec3(0.8)) * smoothstep(0.9975, 0.9998, dot(VIEW, LIGHT));
}
