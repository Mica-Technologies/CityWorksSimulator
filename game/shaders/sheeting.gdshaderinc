// Reflective sheeting and the glass beads in road paint. They send light back to where it came from, so they are bright for
// somebody who looks along a beam, in a headlight's own seat or behind a flashlight, and dark for everybody else. Nothing
// here shines by itself. SENT_BACK is how much of it comes back, beside what any paint does.
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 got = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += got * d;
	if (!LIGHT_IS_DIRECTIONAL) {
		// About three degrees between the lamp and the eye and half of it is gone. Held back close by, where it would turn white.
		float near = exp(-560.0 * (1.0 - clamp(dot(VIEW, LIGHT), 0.0, 1.0))) * smoothstep(0.0, 0.05, d);
		vec3 back = got * near * SENT_BACK;
		DIFFUSE_LIGHT += back / (1.0 + max(back.r, max(back.g, back.b)));
	}
	float a = mix(120.0, 6.0, ROUGHNESS);
	SPECULAR_LIGHT += got * d * pow(clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0), a) * (a + 8.0) / 8.0 * mix(vec3(0.04), ALBEDO, METALLIC) * SPECULAR_AMOUNT;
}
