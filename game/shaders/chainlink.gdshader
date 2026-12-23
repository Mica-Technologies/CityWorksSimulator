shader_type spatial;
// Chain-link fence. UV is metres along and up.
render_mode cull_disabled;
void fragment() {
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) / 0.075;
	vec2 d = abs(fract(q) - 0.5);
	float px = max(fwidth(q.x), fwidth(q.y));
	float w = 0.045;
	float a = max(smoothstep(w + px, w, 0.5 - d.x), smoothstep(w + px, w, 0.5 - d.y));
	// Too fine to draw one by one, the wires become an even veil.
	ALPHA = mix(a, 0.17, smoothstep(0.35, 0.9, px));
	ALBEDO = vec3(0.36, 0.37, 0.38);
	METALLIC = 0.4;
	ROUGHNESS = 0.55;
}
