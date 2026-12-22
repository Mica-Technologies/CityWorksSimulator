shader_type spatial;
// Everything underfoot. kind: 0 asphalt, 1 concrete, 2 kerb, 3 grass strip, 4 terrain, 5 tactile.
#include "common.gdshaderinc"

uniform int kind = 0;
varying vec3 wp;

void vertex() { wp = VERTEX; }

void fragment() {
	vec2 p = wp.xz;
	float broad = texture(noise_tex, p * 0.013).r;
	// A second, turned sample hides the repeat; far away only the broad pattern is left.
	float mid = 0.5 * (texture(noise_tex, p * 0.11).r + texture(noise_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.037).r);
	mid = mix(mid, 0.5 * (broad + texture(noise_tex, p * 0.0031).r), smoothstep(60.0, 260.0, -VERTEX.z));
	float grain = texture(noise_tex, p * 1.9).g;
	float dist = -VERTEX.z;
	float near = 1.0 - smoothstep(12.0, 60.0, dist);
	vec3 col = vec3(0.5);
	float rough = 0.9;
	float soak = 1.0;
	if (kind == 0) {
		float age = UV2.x;
		col = mix(vec3(0.030, 0.031, 0.033), vec3(0.118, 0.115, 0.110), age);
		col *= 0.90 + 0.16 * mid + 0.22 * (broad - 0.5);
		col *= mix(1.0, 0.45 + 1.1 * grain, 0.25 + 0.75 * near);
		// Cracks, sealed with black tar on the older streets.
		float crack = texture(noise_tex, p * 0.035 + vec2(mid * 0.05)).b;
		float c = smoothstep(0.022, 0.006, crack) * smoothstep(0.50, 0.95, age + (broad - 0.5) * 1.1);
		col = mix(col, vec3(0.030), c * 0.62);
		rough = mix(0.93, 0.55, c);
		// Utility cuts: patches of a different age.
		vec2 cell = floor(p / vec2(9.0, 7.0));
		float h = hash(cell);
		vec2 f = abs(fract(p / vec2(9.0, 7.0)) - 0.5);
		float cut = step(0.93, h) * step(f.x, 0.10 + 0.25 * hash(cell + 3.0)) * step(f.y, 0.10 + 0.2 * hash(cell + 9.0));
		col = mix(col, vec3(0.055) * (0.7 + 0.6 * grain), cut * 0.75);
	} else if (kind == 1) {
		col = mix(vec3(0.31, 0.30, 0.275), vec3(0.235, 0.225, 0.205), broad);
		col *= 0.80 + 0.22 * mid + 0.18 * (grain - 0.5) * near;
		// Joints every five feet, along whichever way the slab lies.
		vec2 t = p / 1.52;
		vec2 d = abs(fract(t) - 0.5);
		float j = max(line(0.5 - d.x, 0.005), line(0.5 - d.y, 0.005));
		col *= 1.0 - 0.45 * j * near;
		float v = hash(floor(t) + 40.0);
		col *= 0.95 + 0.08 * v;
		float stain = smoothstep(0.62, 0.8, texture(noise_tex, p * 0.06 + 0.3).r);
		col *= 1.0 - 0.18 * stain;
		rough = 0.92;
	} else if (kind == 2) {
		// Split-faced granite, six-foot lengths.
		float l = wp.x * 0.7 + wp.z * 0.72;
		col = vec3(0.31, 0.307, 0.30) * (0.70 + 0.55 * grain) * (0.88 + 0.2 * mid);
		col *= 1.0 - 0.5 * line(abs(fract(l / 1.83) - 0.5), 0.004) * near;
		rough = 0.85;
	} else if (kind == 3 || kind == 4) {
		float blade = texture(noise_tex, p * 0.9).g;
		vec3 lawn = mix(vec3(0.050, 0.082, 0.020), vec3(0.088, 0.112, 0.034), mid);
		lawn = mix(lawn, vec3(0.13, 0.118, 0.058), smoothstep(0.55, 0.85, broad) * 0.45);
		lawn *= 0.62 + 0.75 * mix(0.5, blade, 0.3 + 0.7 * near);
		col = lawn;
		if (kind == 4) {
			vec3 litter = mix(vec3(0.072, 0.052, 0.030), vec3(0.040, 0.047, 0.020), mid) * (0.6 + 0.8 * blade);
			vec3 yard = mix(vec3(0.115, 0.112, 0.107), vec3(0.17, 0.163, 0.15), smoothstep(0.35, 0.7, broad)) * (0.75 + 0.5 * grain);
			col = mix(col, litter, UV2.x);
			col = mix(col, yard, UV2.y);
			float slope = 1.0 - smoothstep(0.72, 0.88, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
			col = mix(col, vec3(0.27, 0.255, 0.235) * (0.6 + 0.7 * grain), slope * 0.8);
		}
		rough = 1.0;
		soak = 0.35;
	} else {
		// Truncated domes on a red-brown or yellow panel.
		vec2 t = p / 0.06;
		float r = length(fract(t) - 0.5);
		float dome = smoothstep(0.32, 0.2, r);
		col = mix(vec3(0.34, 0.085, 0.045), vec3(0.62, 0.40, 0.03), step(0.55, hash(floor(p / 40.0))));
		col *= 0.72 + 0.35 * mid + 0.35 * (dome - 0.35) * near;
		rough = 0.8;
	}
	wetten(p, col, rough, soak);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = kind == 3 || kind == 4 ? 0.12 : 0.4;
}
