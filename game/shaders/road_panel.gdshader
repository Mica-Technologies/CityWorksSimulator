shader_type spatial;
render_mode depth_draw_opaque;
// Paint put down by hand over a template: coat_tex R is what lies on the road. With `plate` it is the template itself,
// open where mask_tex is, with coat_tex G the paint that missed the opening.
#include "common.gdshaderinc"
uniform sampler2D coat_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec3 color : source_color = vec3(0.73, 0.73, 0.71);
uniform bool plate = false;
uniform float wet_paint = 0.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (plate ? 0.0010 : 0.0007) * distance(CAMERA_POSITION_WORLD, wp);
}
void fragment() {
	vec2 p = wp.xz;
	vec4 c = texture(coat_tex, UV);
	float n = texture(noise_tex, p * 3.1).g * 0.6 + texture(noise_tex, p * 0.9).g * 0.4;
	if (plate) {
		float open_ = texture(mask_tex, UV).r;
		vec3 col = mix(vec3(0.42, 0.43, 0.44), color, smoothstep(0.1, 0.5, c.g + (n - 0.5) * 0.3));
		ALBEDO = col * (0.8 + 0.3 * n);
		METALLIC = 0.5 * (1.0 - smoothstep(0.1, 0.5, c.g));
		ROUGHNESS = 0.42;
		ALPHA = open_ < 0.5 ? 1.0 : 0.0;
	} else {
		float keep = smoothstep(n * 0.8 - 0.05, n * 0.8 + 0.22, c.r);
		vec3 col = color * (0.90 + 0.12 * texture(noise_tex, p * 0.5).r);
		float rough = mix(0.62, 0.16, wet_paint);
		wetten(p, col, rough, 0.5);
		vec2 s = stones(p, 0.30) * 0.10;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0, -s.y)), 0.0)).xyz);
		ALBEDO = clamp(col, 0.0, 1.0);
		ROUGHNESS = clamp(rough, 0.05, 1.0);
		ALPHA = keep * 0.98;
	}
}

#define SENT_BACK (plate ? 0.0 : 0.6)
#include "sheeting.gdshaderinc"
