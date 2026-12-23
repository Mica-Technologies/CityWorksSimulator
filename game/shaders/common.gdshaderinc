// Shared noise. noise_tex: R broad clouds, G fine grain, B cell edges (cracks), A streaks.
global uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float night;
global uniform float wet;
// Where a feeder is down: x, z, radius, and 1 when it is.
global uniform vec4 outage_a;
global uniform vec4 outage_b;

float powered(vec2 p) {
	return 1.0 - max(outage_a.w * step(distance(p, outage_a.xy), outage_a.z), outage_b.w * step(distance(p, outage_b.xy), outage_b.z));
}

float hash(vec2 q) {
	uvec2 u = uvec2(ivec2(floor(q)) + ivec2(65536)) * uvec2(1597334673u, 3812015801u);
	uint n = (u.x ^ u.y) * 1597334673u;
	return float(n >> 8u) / 16777215.0;
}
float edge_px(float d, float w) { return clamp((w - d) / max(w, 0.0001) * w / max(fwidth(d), 0.00001) + 0.5, 0.0, 1.0); }
/// A line of half width w at distance d, fading out where it is thinner than a pixel.
float line(float d, float w) {
	float px = max(fwidth(d), 0.00001);
	return clamp((w - d) / px + 0.5, 0.0, 1.0) * min(1.0, 2.0 * w / px);
}
/// Rain: darker, with a sheen that gathers in the low spots.
void wetten(vec2 p, inout vec3 col, inout float rough, float soak) {
	float pool = smoothstep(0.50, 0.66, texture(noise_tex, p * 0.045).r);
	col *= mix(1.0, mix(0.62, 0.40, pool), wet * soak);
	rough = mix(rough, mix(0.40, 0.05, pool), wet * soak);
}
