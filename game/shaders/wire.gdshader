shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Overhead wire: a flat strip. uv = which edge of it, and its half width. Never thinner than a pixel; far
// off it fades instead, so that it does not break up into dots.
varying float thin;
void vertex() {
	float far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float least = far * 0.72 / (VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1] * -1.0);
	float w = max(UV.y, abs(least));
	thin = clamp(UV.y / w, 0.0, 1.0);
	VERTEX.y += UV.x * (w - UV.y);
}
void fragment() {
	ALBEDO = vec3(0.022, 0.022, 0.025);
	ROUGHNESS = 0.8;
	ALPHA = clamp(0.12 + 0.88 * thin, 0.0, 1.0);
}
