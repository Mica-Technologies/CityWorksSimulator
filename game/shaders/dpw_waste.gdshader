shader_type spatial;
// A mass of pressed rubbish: scraps of every colour, creased and dark between.
#include "common.gdshaderinc"
instance uniform float burn : hint_range(0.0, 1.0) = 0.0;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
vec3 scrap(float h) {
	vec3 c = vec3(0.028, 0.028, 0.031);
	c = mix(c, vec3(0.62, 0.61, 0.57), step(0.34, h));
	c = mix(c, vec3(0.30, 0.19, 0.095), step(0.48, h));
	c = mix(c, vec3(0.10, 0.10, 0.11), step(0.66, h));
	c = mix(c, vec3(0.035, 0.12, 0.29), step(0.80, h));
	c = mix(c, vec3(0.42, 0.045, 0.035), step(0.86, h));
	c = mix(c, vec3(0.05, 0.20, 0.075), step(0.91, h));
	c = mix(c, vec3(0.62, 0.42, 0.05), step(0.96, h));
	return c;
}
void fragment() {
	vec3 w = abs(on);
	vec2 p = w.y > max(w.x, w.z) ? op.xz : (w.x > w.z ? op.zy : op.xy);
	// The nearest of the scraps scattered on a jittered grid, bent by noise.
	vec2 q = p * 4.0 + (textureLod(noise_tex, p * 0.22, 2.0).rb - 0.5) * 1.6;
	vec2 g = floor(q);
	float best = 9.0;
	float next = 9.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 k = g + vec2(float(i), float(j));
		vec2 o = k + vec2(hash(k), hash(k + 71.0)) - q;
		float a = hash(k + 13.0) * 3.14;
		o = vec2(o.x * cos(a) - o.y * sin(a), o.x * sin(a) + o.y * cos(a)) * vec2(1.0, 0.55 + hash(k + 5.0));
		float d = dot(o, o);
		if (d < best) { next = best; best = d; id = hash(k + 31.0); } else if (d < next) next = d;
	}
	float gap = smoothstep(0.0, 0.28, sqrt(next) - sqrt(best));
	float fine = texture(noise_tex, p * 2.3).g;
	vec3 col = mix(vec3(dot(scrap(id), vec3(0.33))), scrap(id), 0.62) * (0.45 + 0.75 * fine) * mix(0.18, 1.0, gap);
	col = mix(col, vec3(0.05, 0.036, 0.022), smoothstep(0.45, 0.8, texture(noise_tex, p * 0.6).r) * 0.6);
	col = mix(col, vec3(0.012), burn * 0.9);
	NORMAL = embossed(NORMAL, VERTEX, (gap * 0.05 + fine * 0.05 + id * 0.02));
	ALBEDO = col;
	ROUGHNESS = mix(0.35, 0.9, step(0.34, id));
	// It burns in patches, deep in the seams.
	float lit = smoothstep(0.42, 0.72, texture(noise_tex, p * 0.31 + vec2(TIME * 0.006, 0.0)).g + (burn - 0.5) * 0.35);
	EMISSION = vec3(1.0, 0.20, 0.015) * burn * lit * smoothstep(0.55, 0.0, gap) * (0.6 + 0.4 * sin(TIME * 5.0 + id * 40.0)) * 3.2;
}
