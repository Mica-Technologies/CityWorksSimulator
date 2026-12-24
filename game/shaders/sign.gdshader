shader_type spatial;
// A road sign: its colours are in the mesh. Sheeting throws headlights and street light back, so it glows a little.

varying flat vec3 ink;

void vertex() {
	// The colours of the mesh are written as they look on a screen.
	ink = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	ALBEDO = ink;
	ROUGHNESS = 0.42;
	EMISSION = ink * 0.06;
}
