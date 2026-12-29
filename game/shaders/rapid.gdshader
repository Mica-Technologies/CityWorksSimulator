shader_type spatial;
render_mode shadows_disabled;
// The two amber lamps of a rapid flashing beacon. COLOR.r is 1 for the right one of the two, COLOR.g is 1 for the small one at the end
// of the bar. All lamps of a crossing read the same clock, so all of them are in step. The pattern is that of MUTCD, 11th
// Edition, 4L.03, 07: a sequence of 800 ms, in which the left, the right, the left, the right and then twice both are
// lit for 50 ms, with 50 ms of dark after each and 250 ms after the last.
uniform float on = 0.0;
// For whoever has asked for less flashing they glow.
uniform bool calm = false;
// The right one of the two has failed.
uniform bool half = false;
varying flat vec2 which;

void vertex() {
	which = COLOR.rg;
}

void fragment() {
	float t = fract(TIME / 0.8) * 16.0;
	int slot = int(t);
	// Sixteen parts of 50 ms: lit in the even ones up to the eleventh, the first four of these by turns.
	bool lit = slot < 12 && slot % 2 == 0 && (slot >= 8 || (slot / 2) % 2 == int(which.x + 0.5));
	float glow = (half && which.x > 0.5 ? 0.0 : on) * (calm ? 0.30 : (lit ? 1.0 : 0.0));
	// Rows of small light-emitting diodes under a clear cover: eight by three.
	vec2 n = which.y > 0.5 ? vec2(1.0) : vec2(8.0, 3.0);
	vec2 g = fract(UV * n) - 0.5;
	float near = 1.0 - smoothstep(0.35, 0.9, max(fwidth(UV.x * n.x), fwidth(UV.y * n.y)));
	float dot_ = mix(0.55, 1.0 - smoothstep(0.20, 0.44, length(g)), near);
	ALBEDO = mix(vec3(0.030, 0.026, 0.022), vec3(0.30, 0.20, 0.07), dot_);
	ROUGHNESS = 0.16;
	SPECULAR = 0.5;
	EMISSION = vec3(1.0, 0.50, 0.03) * glow * (which.y > 0.5 ? 3.0 : 13.0) * (0.35 + dot_);
}
