shader_type spatial;
// A road sign: its colors are in the mesh, or in a picture. Its sheeting sends headlights back (sheeting.gdshaderinc); after
// dark, with no light on it, a sign is dark. Where the alpha of a corner is a half it is the bare aluminum of the back.
uniform vec4 color : source_color = vec4(1.0);
uniform bool pictured = false;
uniform sampler2D face : source_color, hint_default_white, filter_linear_mipmap_anisotropic;

varying flat vec3 ink;
varying flat float bare;

void vertex() {
	// The colours of the mesh are written as they look on a screen.
	ink = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045))) * color.rgb;
	bare = step(COLOR.a * color.a, 0.75);
	if (pictured) {
		ink = color.rgb;
		bare = 0.0;
	}
}

void fragment() {
	ALBEDO = pictured ? texture(face, UV).rgb : ink;
	ROUGHNESS = mix(0.5, 0.55, bare);
	METALLIC = 0.6 * bare;
}

#define SENT_BACK (2.2 * (1.0 - bare))
#include "sheeting.gdshaderinc"
