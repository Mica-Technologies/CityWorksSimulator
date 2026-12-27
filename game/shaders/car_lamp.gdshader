shader_type spatial;
// Car lamps. INSTANCE_CUSTOM: r headlights, g brakes, b left blinker, a right blinker.
// kind 0 headlamp, 1 tail lamp, 2 windows.
#include "common.gdshaderinc"
uniform int kind = 0;
varying flat vec4 on;
varying float side;
// From down the street a headlamp is a point of light, as bright as the one of car_far. From close by one sees the lens,
// and its glow must not swallow the grille beside it.
varying flat float glare;
void vertex() {
	on = INSTANCE_CUSTOM;
	side = VERTEX.x;
	glare = mix(1.5, 7.0, smoothstep(8.0, 55.0, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz)));
}
void fragment() {
	float blink = step(0.5, fract(TIME * 1.4)) * (side > 0.0 ? on.a : on.b);
	if (kind == 0) {
		ALBEDO = vec3(0.72, 0.73, 0.72);
		ROUGHNESS = 0.12;
		EMISSION = vec3(1.0, 0.96, 0.86) * on.r * glare + vec3(1.0, 0.42, 0.02) * blink * 3.0;
	} else {
		ALBEDO = vec3(0.26, 0.010, 0.010);
		ROUGHNESS = 0.2;
		EMISSION = vec3(1.0, 0.02, 0.01) * (on.r * 0.8 + on.g * 5.0) + vec3(1.0, 0.36, 0.02) * blink * 4.0;
	}
}
