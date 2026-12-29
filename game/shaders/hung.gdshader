shader_type spatial;
// Bare steel, cable and plain paint on what swings in the wind: like the plain materials of Hardware, which say what it is.
#include "wind.gdshaderinc"
uniform vec3 color : source_color = vec3(0.5);
uniform float metal = 0.0;
uniform float shine = 0.5;
uniform float roughness_ = 0.5;
uniform sampler2D grain : source_color, hint_default_white;
uniform sampler2D dull : hint_default_white;
varying vec3 at;
varying vec3 side;

void vertex() {
	at = VERTEX * 1.4;
	side = pow(abs(NORMAL), vec3(4.0));
	side /= side.x + side.y + side.z;
	blow(VERTEX, NORMAL, CUSTOM1, CUSTOM2, MODEL_MATRIX);
}

vec4 three(sampler2D t) {
	return texture(t, at.zy) * side.x + texture(t, at.xz) * side.y + texture(t, at.xy) * side.z;
}

void fragment() {
	ALBEDO = color * three(grain).rgb;
	METALLIC = metal;
	SPECULAR = shine;
	ROUGHNESS = roughness_ * three(dull).r;
}
