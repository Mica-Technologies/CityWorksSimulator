shader_type spatial;
// The lettering, the seal and the stripe of the city's trucks: each corner has its own color. Where its alpha is a half
// it is reflective sheeting, which throws headlights and street light back at whoever looks straight at it.
global uniform float night;
varying float sheet;
void vertex() {
	sheet = 1.0 - smoothstep(0.55, 0.9, COLOR.a);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.38;
	float straight = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = COLOR.rgb * sheet * night * (0.10 + 0.75 * straight * straight);
}
