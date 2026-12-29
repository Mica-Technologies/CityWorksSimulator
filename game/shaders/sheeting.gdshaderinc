// Reflective sheeting and the glass beads in road paint: signs, the borders of backplates, cones and barricades, lines on
// the road. The one rule for all of them. They send light back to where it came from, so they are bright for somebody who
// looks along a beam, in a headlight's own seat or behind a flashlight, and dark for everybody else. Nothing here shines by
// itself. SENT_BACK is how well it does so: 2.2 for sheeting, 0.6 for beads in paint, 0 for what does not.
// However strong or near a lamp is, a legend has to be read and red has to stay red. So all lamps together light it no more
// than LAMPS, and each sends back no more than BEAM on top of that: the light of the street would hide the color of the
// sign otherwise. The sun has no limit, and by day it has long filled both.
const float LAMPS = 0.26, BEAM = 0.22;
#ifndef SUN
#define SUN(light) light
#endif
#ifndef GLOSS
#define GLOSS 1.0
#endif

float most(vec3 c) {
	return max(c.r, max(c.g, c.b));
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 got = LIGHT_COLOR * ATTENUATION / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += SUN(got * d);
	} else {
		float w = most(got) * d, room = LAMPS - most(DIFFUSE_LIGHT);
		if (w > 0.0001 && room > 0.0001) DIFFUSE_LIGHT += got * d / w * room * (1.0 - exp(-w / room));
		// About three degrees between the lamp and the eye and half of it is gone. Two headlights are the most there is.
		w = most(got) * SENT_BACK * exp(-560.0 * (1.0 - clamp(dot(VIEW, LIGHT), 0.0, 1.0))) * smoothstep(0.0, 0.05, d);
		room = min(BEAM, LAMPS + 2.0 * BEAM - most(DIFFUSE_LIGHT));
		if (w > 0.0001 && room > 0.0001) DIFFUSE_LIGHT += got / most(got) * room * (1.0 - exp(-w / room));
		got *= SENT_BACK > 0.0 ? 0.0 : 1.0;        // its gloss would lay white over the color
	}
	float a = mix(120.0, 6.0, ROUGHNESS);
	SPECULAR_LIGHT += GLOSS * got * d * pow(clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0), a) * (a + 8.0) / 8.0 * mix(vec3(0.04), ALBEDO, METALLIC) * SPECULAR_AMOUNT;
}
