// Pale paint and sheeting on small things at a signal. White and yellow in full sun against dark trees are so much brighter
// than the rest that the picture gives them a halo, as if they were lit. The sun counts for two fifths on them, and a street
// lamp for the less the nearer it is, or it does the same at night. The sky counts in full, so they look no greyer in the
// shade.
vec3 softened(vec3 light, bool sun) {
	return sun ? light * 0.4 : light / (1.0 + 2.0 * max(light.r, max(light.g, light.b)));
}

#ifndef OWN_LIGHT
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 come = softened(d * ATTENUATION * LIGHT_COLOR / PI, LIGHT_IS_DIRECTIONAL);
	DIFFUSE_LIGHT += come;
	float a = mix(120.0, 6.0, ROUGHNESS);
	SPECULAR_LIGHT += pow(clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0), a) * (a + 8.0) / 8.0 * mix(vec3(0.04), ALBEDO, METALLIC) * come;
}
#endif
