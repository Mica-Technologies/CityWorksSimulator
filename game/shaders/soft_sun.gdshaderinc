// Pale paint and sheeting on small things at a signal. White and yellow in full sun against dark trees are so much brighter
// than the rest that the picture gives them a halo, as if they were lit. The sun counts for half on them; the sky and
// every lamp count in full, so they look no greyer in the shade.
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float k = LIGHT_IS_DIRECTIONAL ? 0.5 : 1.0;
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR * k / PI;
	float a = mix(120.0, 6.0, ROUGHNESS);
	SPECULAR_LIGHT += d * pow(clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0), a) * (a + 8.0) / 8.0 * mix(vec3(0.04), ALBEDO, METALLIC) * ATTENUATION * LIGHT_COLOR * k / PI;
}
