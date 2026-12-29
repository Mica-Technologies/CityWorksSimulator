shader_type spatial;
// A road sign. One picture has every face and every letter (tools/signs/faces.py). What a board shows is between two colors
// in its mesh, and the picture says how far it is from the one to the other: from black to white for a face, which is then
// the picture as it is, and from the sheeting to the ink for a letter. See SignBoard. Its sheeting sends headlights back to
// the driver behind them; after dark, with no light on it, a sign is dark. Where the alpha of a corner is a half it is the
// bare aluminum of the back.
uniform vec4 color : source_color = vec4(1.0);
uniform bool plain = true;         // one color, or those in the mesh, and nothing out of the picture
uniform bool pictured = false;     // all of one face, by the corners of an octagon: the STOP signs of a map
uniform bool papered = false;      // all of a picture of its own, by the corners: the parking signs of a map, whose bare backs are at the top of it
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform float lamp = 0.0;          // a lamp behind it
uniform sampler2D face : source_color, hint_default_white, filter_linear_mipmap_anisotropic;

varying flat vec3 ground;
varying flat vec3 ink;
varying flat float bare;
varying flat float dirt;
varying vec2 spot;

vec3 linear(vec3 c) {
	// The colours of the mesh are written as they look on a screen.
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	bare = step(COLOR.a * color.a, 0.75);
	ground = linear(COLOR.rgb) * color.rgb;
	ink = ground;
	dirt = 0.0;
	spot = VERTEX.xy;
	if (pictured) {
		bare = 0.0;
		ground = vec3(0.0);
		ink = vec3(1.0);
		// Its flat sides are nearer than its corners, and touch the edges of the picture.
		UV = cell.xy + (0.5 + (UV - 0.5) / 0.92388) * cell.zw;
	} else if (papered) {
		bare = step(UV.y, 0.003);
		ground = vec3(0.0);
		ink = vec3(1.0);
	} else if (!plain) {
		ink = linear(CUSTOM0.rgb);
		dirt = CUSTOM0.a;
	}
}

float speck(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + 1.0, vec2(12.99, 78.23)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	ALBEDO = plain && !pictured && !papered ? ground : mix(ground, ink, texture(face, UV).rgb);
	if (dirt > 0.0) {
		ALBEDO = mix(ALBEDO, vec3(0.13, 0.105, 0.075), dirt * smoothstep(0.35, 0.95, 0.6 * speck(spot * 7.0) + 0.4 * speck(spot * 31.0)));
	}
	EMISSION = ALBEDO * lamp;
	ROUGHNESS = mix(0.5, 0.55, bare);
	METALLIC = 0.6 * bare;
}

// How bright a lamp in the street can make it, and how bright the light it sends back to where that came from: a legend has
// to be read however strong or near a lamp is, and red has to stay red. So each is held, and by day the sun has long filled
// it all. There is no gloss, which would lay white over the colors.
const float LAMPS = 0.26, SENT_BACK = 0.22;

float most(vec3 c) {
	return max(c.r, max(c.g, c.b));
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 got = LIGHT_COLOR * ATTENUATION / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += got * d;
	} else {
		float w = most(got) * d, room = LAMPS - most(DIFFUSE_LIGHT);
		if (w > 0.0001 && room > 0.0001) DIFFUSE_LIGHT += got * d / w * room * (1.0 - exp(-w / room));
		// About three degrees between the lamp and the eye and half of it is gone. Two headlights come back beside the lamps
		// of the street, whose color would hide that of the sign otherwise.
		w = most(got) * 2.2 * (1.0 - bare) * exp(-560.0 * (1.0 - clamp(dot(VIEW, LIGHT), 0.0, 1.0))) * smoothstep(0.0, 0.05, d);
		room = min(SENT_BACK, LAMPS + 2.0 * SENT_BACK - most(DIFFUSE_LIGHT));
		if (w > 0.0001 && room > 0.0001) DIFFUSE_LIGHT += got / most(got) * room * (1.0 - exp(-w / room));
	}
}
