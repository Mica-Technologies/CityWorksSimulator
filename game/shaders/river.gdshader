shader_type spatial;
// The river. uv = metres from its middle, and how deep it is; uv2 = white water, and how far the river leans to the side for
// each metre down the map, with 10 more where the lamps of a walk stand along its bank (tools/world/riverfront.mjs).
#include "common.gdshaderinc"
const float LAMPS = 25.0;       // metres between two lamps of the walk, which stand at whole multiples of it
const float LAMP_AT = 66.4;     // from the middle of the river to their row
const float LAMP_UP = 10.0;     // and from the water to their light
varying vec3 wp;
void vertex() { wp = VERTEX; }

mat2 turn(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

void fragment() {
	float o = UV.x;
	float deep = UV.y;
	float lit = step(5.0, UV2.y);
	float lean = UV2.y - 10.0 * lit;
	float white = UV2.x;
	float dist = -VERTEX.z;
	float t = TIME;
	// Along and across the river, so that everything runs with the current round its bends. It is quicker in the middle.
	vec2 p = vec2(o, wp.z);
	float bank = smoothstep(0.0, 1.6, deep);
	float broad = texture(noise_tex, vec2(p.x * 0.0061, p.y * 0.0023 - t * 0.0012)).r;
	float gust = texture(noise_tex, turn(0.7) * p * 0.0047 + vec2(t * 0.003, 0.0)).r;
	// Smooth glides between ruffled patches; rain and white water roughen all of it.
	float rough_ = mix(0.35, 1.25, smoothstep(0.36, 0.66, broad * 0.55 + gust * 0.45)) * mix(0.45, 1.0, bank);
	rough_ = rough_ + white * 2.6 + wet * 0.5;
	vec2 slope = lumps(turn(0.31) * (p * vec2(1.25, 0.8) - vec2(0.0, t * 0.62)), 13.7) * 0.050;
	slope += lumps(turn(-0.83) * (p - vec2(t * 0.10, t * 0.85)), 5.3) * 0.045;
	if (detail > 0.5) {
		float close = 1.0 - smoothstep(30.0, 110.0, dist);
		slope += lumps(turn(1.9) * (p - vec2(-t * 0.16, t * 0.70)), 1.71) * 0.042 * close;
		slope += stones(turn(0.55) * (p - vec2(t * 0.11, t * 0.95)), 1.13) * (0.016 + 0.05 * wet) * close;
	}
	slope *= rough_ * mix(1.0, 0.45, smoothstep(60.0, 420.0, dist));
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	// Tea-colored where it is deep, as rivers from the woods are; the stones of the bed show through where it is not.
	float clear = exp(-max(deep, 0.0) * 1.5);
	float bed = texture(noise_tex, wp.xz * 0.31 + slope * 0.5).g;
	vec3 stone = mix(vec3(0.060, 0.050, 0.030), vec3(0.150, 0.130, 0.092), bed) * mix(1.0, 0.55, smoothstep(0.0, 0.5, deep));
	vec3 col = mix(vec3(0.013, 0.021, 0.016), vec3(0.020, 0.026, 0.017), broad);
	col = mix(col, stone, clear * 0.85);
	// Foam: torn streaks over the rapids, a thin broken line where the water laps at the bank.
	float torn = texture(noise_tex, vec2(p.x * 0.17, p.y * 0.055 - t * 0.075)).g * 0.5 + texture(noise_tex, vec2(p.x * 0.052, p.y * 0.021 - t * 0.026) + 0.3).r * 0.5;
	float foam = white * 0.72 * smoothstep(0.66 - 0.12 * white, 0.86 - 0.12 * white, torn);
	float lap = 0.10 + 0.05 * sin(t * 0.8 + wp.z * 0.21 + 4.0 * broad);
	foam = max(foam, 0.20 * smoothstep(lap, lap - 0.07, deep) * smoothstep(0.42, 0.62, texture(noise_tex, wp.xz * 0.23 + vec2(0.0, t * 0.01)).g) * (1.0 - smoothstep(40.0, 120.0, dist)));
	float rough = mix(0.045, 0.20, smoothstep(20.0, 500.0, dist)) + 0.10 * white + 0.05 * wet;
	float spec = 0.42;
	vec3 glow = vec3(0.0);
	// What stands on the banks, seen in the water. Only High works out true reflections; elsewhere, and where the thing itself is
	// out of the picture, the way of the light says what it would meet: the trees and the wall, or the sky over them.
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v, n);
	float over = r.x - lean * r.z;
	float side = over < 0.0 ? -1.0 : 1.0;
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	float way = (side * 61.0 - o) / (abs(over) < 0.001 ? 0.001 * side : over);
	float at = wp.z + r.z * way;
	float y = r.y * way;
	float crown = 5.6 + 11.0 * smoothstep(0.30, 0.75, texture(noise_tex, vec2(at * 0.0071, side * 0.31)).r) * (0.7 + 0.6 * texture(noise_tex, vec2(at * 0.021, 0.5 + side * 0.2)).g);
	float hidden = smoothstep(crown + 1.6, crown - 1.2, y) * step(0.0, r.y);
	{
		// Where true reflections find nothing they fall back on the bright sky, in specks: some of this covers for them.
		float cover = detail < 1.5 ? 1.0 : 0.6;
		vec3 leaf = mix(vec3(0.030, 0.048, 0.017), vec3(0.075, 0.072, 0.058), smoothstep(5.0, 2.0, y)) * (0.7 + 0.6 * texture(noise_tex, vec2(at * 0.09, y * 0.12)).g);
		spec *= 1.0 - 0.92 * hidden * cover;
		glow += leaf * hidden * cover * fres * (1.0 - night) * (1.0 - 0.45 * wet) * 1.6;
	}
	// At night the sky is too dim to come back by itself, and the river would be a black hole between its banks.
	glow += mix(vec3(0.034, 0.030, 0.030), vec3(0.010, 0.014, 0.026), smoothstep(0.0, 0.5, r.y)) * fres * night * (1.0 - 0.85 * hidden) * (1.0 - 0.4 * wet);
	if (lit * night > 0.01) {
		// The lamps of the walk stand in the water as long trembling streaks.
		float w2 = (LAMP_AT - o) / max(over, 0.02);
		float z2 = wp.z + r.z * w2;
		float dz = abs(fract(z2 / LAMPS + 0.5) - 0.5) * LAMPS;
		float dy = r.y * w2 - LAMP_UP;
		float size = 0.32 + 0.004 * dist;
		glow += vec3(1.0, 0.80, 0.55) * step(0.0, over) * exp(-dz * dz / (size * size) - dy * dy / (2.2 * size * size)) * fres * night * 7.0 * powered(vec2(wp.x - o + LAMP_AT, wp.z));
	}
	col = mix(col, vec3(0.62, 0.66, 0.66), foam);
	rough = mix(rough, 0.75, foam);
	spec = mix(spec, 0.3, foam);
	if (snow > 0.0) {
		// Ice along the edge.
		float ice = snow * smoothstep(0.55, 0.35, deep + (texture(noise_tex, wp.xz * 0.05).r - 0.5) * 0.9);
		col = mix(col, vec3(0.62, 0.68, 0.73), ice);
		rough = mix(rough, 0.6, ice);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = glow;
}
