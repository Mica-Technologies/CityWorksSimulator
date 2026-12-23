shader_type spatial;
// Everything of the sanitation work: colour and roughness come with each corner (COLOR.rgb, COLOR.a), UV.x says how
// much it is metal and UV.y how much dirt it takes. A thing can be crushed along a line: it flattens, bulges and creases.
#include "common.gdshaderinc"
instance uniform float crush : hint_range(0.0, 1.0) = 0.0;
instance uniform vec3 crush_dir = vec3(0.0, 1.0, 0.0);
instance uniform float crush_seed = 0.0;
instance uniform float dirt : hint_range(0.0, 1.0) = 0.35;
instance uniform float soot : hint_range(0.0, 1.0) = 0.0;
instance uniform float indoors : hint_range(0.0, 1.0) = 0.0;     // the inside of a cab: dark after dark, whatever the sky gives
instance uniform float glow : hint_range(0.0, 1.0) = 0.0;
varying vec3 op;
varying vec3 on;
varying float metal;
varying float takes;

vec3 three(vec3 p) {
	return vec3(textureLod(noise_tex, p.xy + p.z * 0.37, 2.0).r, textureLod(noise_tex, p.yz + p.x * 0.41 + 0.3, 2.0).r, textureLod(noise_tex, p.zx + p.y * 0.43 + 0.6, 2.0).r) - 0.5;
}

void vertex() {
	metal = UV.x;
	takes = UV.y;
	op = VERTEX;
	on = NORMAL;
	if (crush > 0.001) {
		vec3 d = normalize(crush_dir);
		float a = dot(VERTEX, d);
		vec3 off = VERTEX - d * a;
		vec3 n1 = three(op * 0.55 + crush_seed);
		vec3 n2 = three(op * 1.7 + crush_seed * 1.7);
		float c = crush;
		VERTEX = off * (1.0 + 0.22 * c) + d * a * (1.0 - 0.80 * c);
		VERTEX += (n1 * 1.0 + n2 * 0.42) * c * (1.6 - 0.8 * c) * min(0.42, length(op) * 0.9);
	}
}

void fragment() {
	vec3 w = abs(on);
	vec2 p = w.y > max(w.x, w.z) ? op.xz : (w.x > w.z ? op.zy : op.xy);
	vec3 col = COLOR.rgb;
	float rough = COLOR.a;
	float broad = texture(noise_tex, p * 0.31).r;
	float fine = texture(noise_tex, p * 1.9).g;
	float streak = texture(noise_tex, vec2(p.x * 2.6, p.y * 0.16)).r;
	// Road dirt from below, streaks down the sides, muck where it is handled.
	float g = takes * dirt * (smoothstep(0.40, 0.95, broad) * 0.5 + smoothstep(0.50, 0.85, streak) * 0.8 * (1.0 - w.y) + 0.25);
	g = clamp(g * (0.7 + 0.6 * fine), 0.0, 0.92);
	col = mix(col, vec3(0.050, 0.043, 0.034), g);
	rough = mix(rough, 0.88, g);
	// Bare edges where paint has gone.
	float chip = takes * smoothstep(0.62, 0.80, dirt) * smoothstep(0.66, 0.74, broad * 0.6 + fine * 0.5);
	col = mix(col, vec3(0.13, 0.055, 0.025), chip * 0.9);
	rough = mix(rough, 0.95, chip);
	col = mix(col, vec3(0.012), soot);
	if (crush > 0.02) {
		vec3 f = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
		f *= sign(dot(f, VIEW));
		NORMAL = normalize(mix(NORMAL, f, min(0.85, crush * 1.4)));
		col *= 1.0 - 0.45 * crush * smoothstep(0.35, 0.65, broad);
	}
	float r2 = rough;
	wetten(p, col, r2, 0.35);
	ALBEDO = col * (1.0 - 0.74 * indoors * night);
	ROUGHNESS = clamp(r2, 0.03, 1.0);
	METALLIC = metal * (1.0 - g) * (1.0 - chip);
	SPECULAR = 0.5 * (1.0 - 0.8 * indoors * night);
	EMISSION = vec3(1.0, 0.28, 0.03) * glow * smoothstep(0.35, 0.7, fine + broad * 0.4) * 6.0;
}
