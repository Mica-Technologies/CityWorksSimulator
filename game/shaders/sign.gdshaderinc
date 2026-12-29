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

#ifdef HUNG
#include "wind.gdshaderinc"
#endif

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
#ifdef HUNG
	blow(VERTEX, NORMAL, vec4(0.0), vec4(0.0), MODEL_MATRIX);
#endif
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

#define SENT_BACK (2.2 * (1.0 - bare))
#define GLOSS 0.0
#include "sheeting.gdshaderinc"
