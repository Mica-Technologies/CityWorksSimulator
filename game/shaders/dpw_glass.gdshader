shader_type spatial;
render_mode cull_back, depth_draw_never;
// Cab glass: tinted, and more of a mirror the flatter one looks at it.
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.015, 0.022, 0.024);
	ROUGHNESS = 0.03;
	METALLIC = 0.25;
	SPECULAR = 0.8;
	ALPHA = mix(0.52, 0.94, f);
}
