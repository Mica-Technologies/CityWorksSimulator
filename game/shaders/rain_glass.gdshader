shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Rain on a windshield with two wipers. UV is in metres on the glass, from its lower left corner. Where a blade has just
// passed there is none, and it gathers again until the next pass.
uniform float phase = 0.0;            // of the wipers, in radians: 0 parked, PI at the far end of the sweep
uniform float amount = 0.0;
uniform float reach = 0.92;
uniform float from = 0.06;
uniform float sweep = 1.5;
uniform vec2 left = vec2(0.10, 0.02);
uniform vec2 right = vec2(1.24, 0.02);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5);
}

float since(vec2 at, vec2 hub) {
	vec2 d = at - hub;
	float a = (atan(d.y, d.x) - from) / sweep;
	if (length(d) > reach || length(d) < 0.12 || a < 0.0 || a > 1.0) return 1.0;
	float there = acos(1.0 - 2.0 * a);
	return min(mod(phase - there, TAU), mod(phase + there, TAU)) / TAU;
}

void fragment() {
	float gathered = clamp(min(since(UV, left), since(UV, right)) * 1.6, 0.0, 1.0);
	float near = 0.0;
	for (int k = 0; k < 2; k++) {
		float size = k == 0 ? 0.020 : 0.034;
		vec2 cell = floor(UV / size);
		vec2 at = fract(UV / size) - 0.5;
		float r = hash(cell + float(k) * 17.0);
		vec2 mid = (vec2(hash(cell + 3.1), hash(cell + 8.7)) - 0.5) * 0.5;
		float big = 0.10 + 0.16 * hash(cell + 5.3);
		near = max(near, step(r, gathered * amount * 0.55) * smoothstep(big, big * 0.6, length((at - mid) * vec2(1.0, 0.85))));
	}
	ALBEDO = vec3(0.62, 0.67, 0.72);
	ALPHA = near * 0.30 + gathered * amount * 0.05;
}
