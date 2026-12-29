// Reflective sheeting and the glass beads in road paint. They send light back to where it came from, so they are bright for
// somebody who looks along a beam, in a headlight's own seat or behind a flashlight, and dark for everybody else. Nothing
// here shines by itself. SENT_BACK is how much of it comes back, beside what any paint does.
#ifndef MOST
#define MOST 0.26
#endif
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 got = LIGHT_COLOR * ATTENUATION / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += got * d;
	} else {
		// About three degrees between the lamp and the eye and half of it is gone.
		float near = exp(-560.0 * (1.0 - clamp(dot(VIEW, LIGHT), 0.0, 1.0))) * smoothstep(0.0, 0.05, d);
		vec3 want = got * (d + near * SENT_BACK);
		// All lamps together never make it brighter than MOST, however strong or near they are: a legend has to be read,
		// and red has to stay red. The sun, which comes first, has long filled that by day.
		float w = max(want.r, max(want.g, want.b));
		float room = MOST - max(DIFFUSE_LIGHT.r, max(DIFFUSE_LIGHT.g, DIFFUSE_LIGHT.b));
		if (w > 0.0001 && room > 0.0001) DIFFUSE_LIGHT += want / w * room * (1.0 - exp(-w / room));
		got *= SENT_BACK > 0.0 ? 0.0 : 1.0;        // its gloss would lay white over the color
	}
	float a = mix(120.0, 6.0, ROUGHNESS);
	SPECULAR_LIGHT += got * d * pow(clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0), a) * (a + 8.0) / 8.0 * mix(vec3(0.04), ALBEDO, METALLIC) * SPECULAR_AMOUNT;
}
