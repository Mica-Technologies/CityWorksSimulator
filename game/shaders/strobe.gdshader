shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled;
// The amber lamps of a truck at work. UV.x is when in its round a lamp comes on. UV.y is 1 for the row at the back, which
// fills up from right to left and starts again: pass on the left. The others blink twice, then wait.
// For whoever has asked for less flashing they glow.
uniform bool calm = false;
void fragment() {
	float t = fract(TIME / (UV.y > 0.5 ? 1.6 : 0.9) - (UV.y > 0.5 ? 0.0 : UV.x));
	float on = UV.y > 0.5 ? step(UV.x * 0.8, t) * step(t, 0.9) : max(step(t, 0.09), step(0.17, t) * step(t, 0.26));
	on = calm ? 0.35 : on;
	ALBEDO = vec3(1.0, 0.42, 0.03) * on * 5.0;
}
