shader_type spatial;
#include "car.gdshaderinc"
// A whole car from a distance, in one piece. uv = red, green; uv2 = blue, what it is: roughness, 2 paint
// (the instance's own colour), 3 headlamp, 4 tail lamp. INSTANCE_CUSTOM as in car_lamp.gdshader.
varying flat vec4 on;
varying vec4 tint;
varying float side;
void vertex() {
	on = vec4(headlamps(INSTANCE_CUSTOM), INSTANCE_CUSTOM.gb, right_blinker(INSTANCE_CUSTOM));
	tint = COLOR;
	side = VERTEX.x;
}
void fragment() {
	float what = UV2.y;
	ALBEDO = vec3(UV, UV2.x);
	ROUGHNESS = clamp(what, 0.05, 1.0);
	if (what > 1.5) {
		if (what < 2.5) {
			ALBEDO = tint.rgb;
			ROUGHNESS = 0.30;
			METALLIC = 0.12;
		} else {
			float blink = step(0.5, fract(TIME * 1.4)) * (side > 0.0 ? on.a : on.b);
			ROUGHNESS = 0.2;
			if (what < 3.5) EMISSION = vec3(1.0, 0.96, 0.86) * on.r * 7.0 + vec3(1.0, 0.42, 0.02) * blink * 3.0;
			else EMISSION = vec3(1.0, 0.02, 0.01) * (on.r * 0.8 + on.g * 5.0) + vec3(1.0, 0.36, 0.02) * blink * 4.0;
		}
	}
}
