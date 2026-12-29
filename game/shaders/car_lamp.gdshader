shader_type spatial;
// Car lamps. INSTANCE_CUSTOM: r headlights, g brakes, b left blinker, a right blinker.
// kind 0 headlamp, 1 tail lamp. Close by one looks through the lens at what is a finger's breadth behind it: a row of
// bright bowls in a dark housing, or the ribs of a red one. UV2.x is 1 on a round lamp, which is one bowl: UV is the place
// on it from its middle.
#include "common.gdshaderinc"
#include "car.gdshaderinc"
uniform int kind = 0;
varying flat vec4 on;
varying float side;
// From down the street a headlamp is a point of light, as bright as the one of car_far. From close by one sees the lens,
// and its glow must not swallow the grille beside it.
varying flat float glare;
varying vec3 at;
varying flat vec3 eye;
void vertex() {
	on = vec4(headlamps(INSTANCE_CUSTOM), INSTANCE_CUSTOM.gb, right_blinker(INSTANCE_CUSTOM));
	side = VERTEX.x;
	at = VERTEX;
	eye = eye_from(MODEL_MATRIX, CAMERA_POSITION_WORLD);
	glare = mix(1.5, 7.0, smoothstep(8.0, 55.0, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz)));
}
void fragment() {
	float blink = step(0.5, fract(TIME * 1.4)) * (side > 0.0 ? on.a : on.b);
	vec3 d = at - eye;
	float far = length(d);
	d /= far;
	float near = 1.0 - smoothstep(9.0, 22.0, far);
	vec3 deep = at + d * min(0.045 / max(abs(d.z), 0.3), 0.12);
	bool round_ = UV2.x > 0.5;
	if (kind == 0) {
		float bowl = round_ ? length(UV) * 0.85 : abs(fract((abs(deep.x) + deep.z * 0.6) / 0.105) - 0.5) * 2.0;           // 0 in the middle of one, 1 between two
		float bright = (1.0 - smoothstep(0.72, 0.84, bowl)) * mix(1.0, 0.45, smoothstep(0.16, 0.30, bowl) * (1.0 - smoothstep(0.42, 0.62, bowl)));
		ALBEDO = mix(vec3(0.60, 0.61, 0.60), mix(vec3(0.045), vec3(0.74, 0.75, 0.75), bright), near);
		METALLIC = 0.5 * near * bright;
		ROUGHNESS = 0.10;
		EMISSION = vec3(1.0, 0.96, 0.86) * on.r * glare + vec3(1.0, 0.42, 0.02) * blink * 3.0;
	} else {
		float rib = abs(fract(deep.y / 0.026) - 0.5) * 2.0;
		float cell = smoothstep(0.90, 0.97, round_ ? length(UV) : abs(fract((abs(deep.x) + deep.z * 0.6) / 0.14) - 0.5) * 2.0);
		ALBEDO = vec3(0.26, 0.010, 0.010) * mix(1.0, (0.62 + 0.75 * rib) * (1.0 - 0.6 * cell), near);
		ROUGHNESS = 0.14;
		EMISSION = vec3(1.0, 0.02, 0.01) * (on.r * 0.8 + on.g * 5.0) + vec3(1.0, 0.36, 0.02) * blink * 4.0;
	}
}
