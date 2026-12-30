shader_type spatial;
// The metro: stations, tunnels and trains. uv = red, green; uv2 = blue, and what it is made of (the whole number) with the light
// that falls on it from the lamps nearby (the rest): 0 paint, 1 tile, 2 concrete, 3 a lamp, 4 metal, 5 stones, 6 domes, 7 floor,
// 8 terrazzo, 9 enamel panels, 10 mosaic.
#include "common.gdshaderinc"
varying vec3 wp;
varying vec3 wn;
varying float share;                    // of its light, for what is laid along the tracks (MetroBed)
instance uniform float below = 0.0;     // 1 under the ground, where little light comes from all around
void vertex() {
	// On a train the pattern goes along with it.
	wp = VERTEX;
	wn = NORMAL;
	share = INSTANCE_CUSTOM.x > 0.0 ? mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, VERTEX.x / 4.0) : 1.0;
}
void fragment() {
	int kind = int(floor(UV2.y));
	float lit = fract(UV2.y) / 0.98 * share;
	vec3 col = vec3(UV, UV2.x);
	vec3 n = abs(wn);
	vec2 p = n.y > 0.6 ? wp.xz : vec2(n.x > n.z ? wp.z : wp.x, wp.y);
	float px = max(fwidth(p.x), fwidth(p.y));
	float rough = 0.8;
	float grain = texture(noise_tex, p * 0.23).r;
	if (kind == 1) {
		vec2 q = vec2(p.x + 0.075 * step(1.0, mod(p.y / 0.075, 2.0)), p.y) / vec2(0.15, 0.075);
		vec2 e = min(fract(q), 1.0 - fract(q)) * vec2(0.15, 0.075);
		float seam = (1.0 - smoothstep(0.0015, 0.0035 + px, min(e.x, e.y))) * clamp(1.6 - px * 120.0, 0.0, 1.0);
		col *= 0.95 + 0.08 * hash(q);
		col = mix(col, col * 0.55, seam);
		// Years of brake dust: in clouds, and in streaks that run down.
		col *= 1.0 - 0.20 * smoothstep(0.42, 0.75, texture(noise_tex, vec2(p.x * 0.9, p.y * 0.06)).r) - 0.10 * smoothstep(0.45, 0.8, grain);
		rough = mix(0.22, 0.8, seam);
	} else if (kind == 2) {
		col *= 0.80 + 0.36 * grain;
		vec2 e = min(fract(p / vec2(2.5, 1.6)), 1.0 - fract(p / vec2(2.5, 1.6))) * vec2(2.5, 1.6);
		col *= 1.0 - 0.3 * (1.0 - smoothstep(0.006, 0.014 + px, min(e.x, e.y))) * clamp(1.5 - px * 40.0, 0.0, 1.0);
		rough = 0.92;
	} else if (kind == 4) {
		col *= 0.93 + 0.12 * texture(noise_tex, vec2(p.x * 0.05, p.y * 2.0)).a;
		rough = 0.34;
		METALLIC = 0.35;
	} else if (kind == 5) {
		col *= 0.55 + 0.75 * texture(noise_tex, p * 1.7).b * (0.7 + 0.5 * grain);
		rough = 0.97;
	} else if (kind == 6) {
		vec2 e = fract(p / 0.06) - 0.5;
		float d = length(e);
		float close = clamp(1.5 - px * 60.0, 0.0, 1.0);
		col *= mix(1.0, 1.0 + 0.25 * (1.0 - smoothstep(0.18, 0.24, d)) - 0.25 * smoothstep(0.22, 0.27, d) * (1.0 - smoothstep(0.27, 0.36, d)), close);
		// The light comes from above and a little from one side.
		vec2 slope = (e / max(d, 0.01)) * smoothstep(0.16, 0.24, d) * (1.0 - smoothstep(0.27, 0.36, d)) * close;
		lit *= 1.0 + 0.55 * dot(slope, vec2(0.6, 0.8));
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz * 0.6);
		col *= 0.80 + 0.32 * texture(noise_tex, p * 0.9).r;
		rough = 0.7;
	} else if (kind == 7) {
		vec2 e = min(fract(p / 0.6), 1.0 - fract(p / 0.6)) * 0.6;
		col *= 0.86 + 0.22 * texture(noise_tex, p * 1.3).g;
		col *= 0.92 + 0.12 * hash(floor(p / 0.6));
		col *= 1.0 - 0.35 * (1.0 - smoothstep(0.002, 0.005 + px, min(e.x, e.y))) * clamp(1.5 - px * 60.0, 0.0, 1.0);
		rough = 0.45;
	} else if (kind == 8) {
		// Chips of stone in cement, ground flat, with brass strips between the slabs.
		vec2 e = min(fract(p / 1.2), 1.0 - fract(p / 1.2)) * 1.2;
		float fine = clamp(1.5 - px * 160.0, 0.0, 1.0);
		float chip = hash(floor(p / 0.011 + 3.0 * texture(noise_tex, p * 3.1).rg));
		col *= 1.0 + fine * (0.55 * step(0.86, chip) - 0.45 * step(chip, 0.16));
		col *= 0.80 + 0.34 * texture(noise_tex, p * 0.11).r;
		col *= 1.0 - 0.22 * smoothstep(0.55, 0.8, texture(noise_tex, p * 0.63).r);
		col = mix(col, vec3(0.20, 0.15, 0.07), (1.0 - smoothstep(0.002, 0.004 + px, min(e.x, e.y))) * clamp(1.5 - px * 60.0, 0.0, 1.0));
		rough = 0.35;
	} else if (kind == 9) {
		vec2 s = vec2(1.5, 1.05);
		vec2 q = p / s + vec2(0.0, 0.02);
		vec2 e = min(fract(q), 1.0 - fract(q)) * s;
		float near = clamp(1.6 - px * 60.0, 0.0, 1.0);
		col *= 0.96 + 0.06 * hash(floor(q));
		col *= 1.0 - 0.16 * smoothstep(0.45, 0.8, texture(noise_tex, vec2(p.x * 0.7, p.y * 0.05)).r);
		col *= 1.0 - 0.75 * (1.0 - smoothstep(0.004, 0.007 + px, min(e.x, e.y))) * near;
		col *= 1.0 + 0.14 * (smoothstep(0.007, 0.010, min(e.x, e.y)) - smoothstep(0.012, 0.022, min(e.x, e.y))) * near;
		col *= 1.0 - 0.6 * (1.0 - smoothstep(0.006, 0.009 + px, length(e - 0.045))) * near;
		rough = 0.28;
	} else if (kind == 10) {
		vec2 e = min(fract(p / 0.025), 1.0 - fract(p / 0.025));
		float near = clamp(1.5 - px * 60.0, 0.0, 1.0);
		col *= mix(1.0, 0.72 + 0.5 * hash(floor(p / 0.025)), near);
		col *= 1.0 - 0.4 * (1.0 - smoothstep(0.05, 0.12, min(e.x, e.y))) * near;
		rough = 0.3;
	} else {
		col *= 0.94 + 0.1 * grain;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	AO = 1.0 - 0.85 * below;
	EMISSION = kind == 3 ? col * (1.0 + 2.2 * lit / max(share, 0.001)) : col * lit * (0.80 + 0.20 * wn.y + 0.07 * (wn.x * 0.8 + wn.z * 0.6));
}
