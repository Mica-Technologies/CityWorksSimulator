shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Water that stands in the street. UV.x is 0 where the piece ends, UV2.x is how deep it was over the road at first and UV2.y the height it stood at then:
// it goes down as the whole of it is lowered, and the road comes out of it where it is no longer deep enough.
#include "common.gdshaderinc"
varying vec3 wp;
varying float deep;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	deep = min(UV2.x - (UV2.y - wp.y), 0.14 * UV.x - 0.02);
}

void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	float a = texture(noise_tex, p * 0.09 + vec2(t * 0.010, t * 0.016)).r - texture(noise_tex, p * 0.09 + vec2(0.012 + t * 0.010, t * 0.016)).r;
	float b = texture(noise_tex, p * 0.9 + vec2(t * 0.03, -t * 0.05)).g - texture(noise_tex, p * 0.9 + vec2(0.02 + t * 0.03, -t * 0.05)).g;
	float far = clamp(-VERTEX.z / 40.0, 0.0, 1.0);
	vec3 n = normalize(vec3(a * 0.7 + b * 0.22 * (1.0 - far), 1.0, a * 0.5 - b * 0.22 * (1.0 - far)));
	float shore = smoothstep(0.0, 0.035, deep + (texture(noise_tex, p * 0.35).r - 0.5) * 0.06);
	if (shore < 0.02) discard;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(vec3(0.055, 0.045, 0.030), vec3(0.075, 0.060, 0.040), texture(noise_tex, p * 0.05).r);
	ALPHA = shore * mix(0.55, 0.96, smoothstep(0.0, 0.16, deep));
	ROUGHNESS = 0.07;
	SPECULAR = 0.55;
}
