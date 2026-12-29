shader_type spatial;
// Yellow sheeting that throws light back to where it came from. By day it is a dull bright yellow. At night it lights up for
// whoever looks along his own headlights or torch, and is dark for everybody else.
uniform vec3 color : source_color = vec3(0.84, 0.53, 0.025);

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.85;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 come = d * ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += come;
	// Four degrees off it is over, and at one it is full. A street light is never that near to the eye.
	if (!LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += min(come * 60.0, vec3(0.55)) * smoothstep(0.9975, 0.9998, dot(VIEW, LIGHT));
}
