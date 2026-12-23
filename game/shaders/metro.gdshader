shader_type spatial;
// The metro: stations, tunnels and trains. uv = red, green; uv2 = blue, and what it is made of (the whole number) with the light
// that falls on it from the lamps nearby (the rest): 0 paint, 1 tile, 2 concrete, 3 a lamp, 4 metal, 5 stones, 6 domes, 7 floor.
#include "common.gdshaderinc"
varying vec3 wp;
varying vec3 wn;
instance uniform float below = 0.0;     // 1 under the ground, where little light comes from all around
void vertex() {
	// On a train the pattern goes along with it.
	wp = VERTEX;
	wn = NORMAL;
}
void fragment() {
	int kind = int(floor(UV2.y));
	float lit = fract(UV2.y) / 0.98;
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
		rough = 0.7;
	} else if (kind == 7) {
		vec2 e = min(fract(p / 0.6), 1.0 - fract(p / 0.6)) * 0.6;
		col *= 0.86 + 0.22 * texture(noise_tex, p * 1.3).g;
		col *= 0.92 + 0.12 * hash(floor(p / 0.6));
		col *= 1.0 - 0.35 * (1.0 - smoothstep(0.002, 0.005 + px, min(e.x, e.y))) * clamp(1.5 - px * 60.0, 0.0, 1.0);
		rough = 0.45;
	} else {
		col *= 0.94 + 0.1 * grain;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	AO = 1.0 - 0.85 * below;
	EMISSION = kind == 3 ? col * (1.0 + 2.2 * lit) : col * lit * (0.80 + 0.20 * wn.y);
}
