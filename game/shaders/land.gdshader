shader_type spatial;
// Everything underfoot. kind: 0 asphalt, 1 concrete, 2 kerb, 3 grass strip, 4 terrain, 5 tactile.
#include "common.gdshaderinc"

uniform int kind = 0;
// On a slab of its own rather than in the ground of the map: where it is, and how old.
uniform bool placed = false;
uniform float age_of = 0.35;
// Of a desert. The ground is soil, gravel and packed earth: uv2 = how wild (or which gravel), how bare; below
// nothing it is watered lawn.
uniform float dry = 0.0;
varying vec3 wp;
// How finely stones and grass are given depth near the eye: 0 not at all.
global uniform float ground_depth;

// How high the ground stands at p, 0 to 1: clumps of grass, crowded stones, or soil with a stone here and there.
// `of` is how much of each.
float height(vec2 p, vec3 of, float lod) {
	vec4 a = textureLod(noise_tex, p * 0.83, lod);
	float h = 0.0;
	if (of.x > 0.01) h += of.x * (0.62 * a.g + 0.38 * textureLod(noise_tex, p * 2.3 + 0.31, lod + 1.5).r);
	if (of.y > 0.01) h += of.y * smoothstep(0.02, 0.42, textureLod(noise_tex, p * 1.9, lod + 1.0).b) * (0.55 + 0.45 * a.g);
	if (of.z > 0.01) {
		float peb = smoothstep(0.30, 0.62, textureLod(noise_tex, p * 0.95 + 0.17, lod + 0.2).b) * step(0.5, textureLod(noise_tex, p * 0.31, lod).g + 0.02);
		h += of.z * max(0.30 * a.r + 0.22 * a.g, peb * 0.95);
	}
	return h;
}

void vertex() { wp = placed ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX; }

void fragment() {
	vec2 p = wp.xz;
	float tall = 0.5, sunk = 0.0;
	vec2 leans = vec2(0.0);
	if ((kind == 3 || kind == 4) && ground_depth > 0.5 && snow < 0.3) {
		float reach = ground_depth > 1.5 ? 26.0 : 16.0;
		float away = -VERTEX.z;
		sunk = 1.0 - smoothstep(reach * 0.45, reach, away);
		if (sunk > 0.0) {
			// One looks along the ground into it until something stands in the way.
			float green = dry > 0.0 ? (placed ? 0.0 : smoothstep(-0.25, -0.65, UV2.x)) : 1.0 - (placed ? 0.0 : clamp(UV2.y, 0.0, 1.0));
			vec3 of = vec3(green, (1.0 - green) * (dry > 0.0 && kind == 4 ? 0.0 : 1.0), (1.0 - green) * (dry > 0.0 && kind == 4 ? 1.0 : 0.0));
			vec3 to = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
			float deep = (0.060 * of.x + 0.030 * of.y + 0.034 * of.z) * sunk;
			vec2 run = -to.xz / max(to.y, 0.22) * deep;
			float lod = max(log2(away * 0.55 / max(to.y, 0.3)), 0.0);
			int n = ground_depth > 1.5 ? 18 : 10;
			float every = 1.0 / float(n), at = 0.0, h = height(p, of, lod), was = h;
			for (int i = 0; i < n && 1.0 - at > h; i++) {
				at += every;
				was = h;
				h = height(p + run * at, of, lod);
			}
			float over = h - (1.0 - at), under = (1.0 - at + every) - was;
			at -= every * clamp(over / max(over + under, 0.0001), 0.0, 1.0) * step(0.0001, at);
			p += run * at;
			tall = height(p, of, lod);
			float e = 0.006 * max(1.0, away * 0.4);
			leans = -vec2(height(p + vec2(e, 0.0), of, lod) - tall, height(p + vec2(0.0, e), of, lod) - tall) * deep / e;
		}
	}
	float broad = texture(noise_tex, p * 0.013).r;
	// A second, turned sample hides the repeat; far away only the broad pattern is left.
	float mid = 0.5 * (texture(noise_tex, p * 0.11).r + texture(noise_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.037).r);
	mid = mix(mid, 0.5 * (broad + texture(noise_tex, p * 0.0031).r), smoothstep(60.0, 260.0, -VERTEX.z));
	float grain = texture(noise_tex, p * 1.9).g;
	float dist = -VERTEX.z;
	// At the very edge of a triangle these can run past what was put in.
	vec2 mixed = placed ? vec2(age_of, 0.0) : clamp(UV2, 0.0, 1.0);
	float lush = 1.0;
	if (dry > 0.0) lush = placed ? 0.0 : smoothstep(-0.25, -0.65, UV2.x);
	float near = 1.0 - smoothstep(12.0, 60.0, dist);
	vec3 col = vec3(0.5);
	float rough = 0.9;
	float soak = 1.0;
	vec2 slope = vec2(0.0);      // of the relief, x and z
	float up_close = detail > 0.5 ? 1.0 - smoothstep(14.0, 45.0, dist) : 0.0;
	if (kind == 0) {
		float age = mixed.x;
		col = mix(vec3(0.030, 0.031, 0.033), vec3(0.118, 0.115, 0.110), age);
		col *= 0.90 + 0.16 * mid + 0.22 * (broad - 0.5);
		col *= mix(1.0, 0.45 + 1.1 * grain, 0.25 + 0.75 * near);
		// Bleached by the sun, with sand blown over it.
		if (dry > 0.0) col = mix(col * 1.05, vec3(0.15, 0.118, 0.082), 0.05 + 0.16 * smoothstep(0.55, 0.80, mid));
		// Cracks, sealed with black tar on the older streets.
		float crack = texture(noise_tex, p * 0.035 + vec2(mid * 0.05)).b;
		float c = smoothstep(0.022, 0.006, crack) * smoothstep(0.50, 0.95, age + (broad - 0.5) * 1.1);
		col = mix(col, vec3(0.030), c * 0.62);
		rough = mix(0.93, 0.55, c);
		if (dry > 0.0) {
			// Heat opens it everywhere, and every few years somebody pours tar along the cracks: thin black lines that wander,
			// between fields that were laid or worn at different times.
			vec2 w = p + 5.0 * vec2(texture(noise_tex, p * 0.021).g, texture(noise_tex, p.yx * 0.019 + 0.5).g);
			vec2 lay = floor(w / vec2(17.0, 13.0));
			col *= 0.87 + 0.26 * hash(lay + 71.0);
			vec2 g = (0.5 - abs(fract(w / vec2(17.0, 13.0)) - 0.5)) * vec2(17.0, 13.0);
			float tar = max(line(g.x, 0.045) * step(0.35, hash(lay + 17.0)), line(g.y, 0.045) * step(0.35, hash(lay + 29.0)));
			col = mix(col, vec3(0.026), tar * 0.7);
			rough = mix(rough, 0.5, tar);
		}
		// Utility cuts: patches of a different age.
		vec2 cell = floor(p / vec2(9.0, 7.0));
		float h = hash(cell);
		vec2 f = abs(fract(p / vec2(9.0, 7.0)) - 0.5);
		float cut = step(0.93, h) * step(f.x, 0.10 + 0.25 * hash(cell + 3.0)) * step(f.y, 0.10 + 0.2 * hash(cell + 9.0));
		col = mix(col, vec3(0.055) * (0.7 + 0.6 * grain), cut * 0.75);
		if (up_close > 0.0) {
			slope = stones(p, 0.30) * 0.26 + lumps(p, 2.3) * 0.03;
			slope *= mix(1.0, 0.15, c);
			// Bare stone shows where the tar has worn off.
			col += vec3(0.055, 0.052, 0.047) * smoothstep(0.62, 0.86, texture(noise_tex, p * 3.7).g) * (0.35 + age) * up_close;
		}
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
		if (up_close > 0.0) slope = stones(p, 0.4) * 0.10 + lumps(p, 1.9) * 0.02 + vec2(j > 0.4 ? 0.25 : 0.0);
	} else if (kind == 2) {
		// Split-faced granite, six-foot lengths.
		float l = wp.x * 0.7 + wp.z * 0.72;
		col = vec3(0.31, 0.307, 0.30) * (0.70 + 0.55 * grain) * (0.88 + 0.2 * mid);
		col *= 1.0 - 0.5 * line(abs(fract(l / 1.83) - 0.5), 0.004) * near;
		rough = 0.85;
		if (up_close > 0.0) slope = stones(p + wp.y, 0.8) * 0.5;
	} else if (kind == 3 || kind == 4) {
		float blade = texture(noise_tex, p * 0.9).g;
		col = lawn(p, broad, mid);
		col *= 0.58 + 0.80 * mix(0.5, blade, 0.3 + 0.7 * near);
		if (up_close > 0.0) slope = (stones(p, 0.55) * 0.35 + lumps(p, 1.3) * 0.16);
		if (dry > 0.0) {
			float stone = texture(noise_tex, p * 0.63).g;
			vec3 soil = mix(vec3(0.200, 0.136, 0.078), vec3(0.268, 0.196, 0.122), mid);
			soil = mix(soil, vec3(0.180, 0.106, 0.058), smoothstep(0.45, 0.75, broad) * 0.65);
			soil *= mix(1.0, 0.66 + 0.68 * mix(stone, grain, 0.5), 0.25 + 0.75 * near);
			if (kind == 4) {
				// Scrub too far off to be planted: dark spots, thicker where it is wild.
				float spot = texture(noise_tex, p * 0.0043).g * 0.7 + texture(noise_tex, p * 0.0117 + 0.37).g * 0.3;
				float far_ = smoothstep(130.0, 260.0, dist);
				soil = mix(soil, vec3(0.070, 0.066, 0.034), smoothstep(0.58 - 0.10 * mixed.x, 0.66 - 0.08 * mixed.x, spot) * 0.8 * far_ * smoothstep(0.1, 0.4, mixed.x));
				vec3 bare = mix(vec3(0.195, 0.165, 0.128), vec3(0.240, 0.205, 0.158), broad) * (0.78 + 0.44 * grain);
				soil = mix(soil, bare, mixed.y);
				float steep = 1.0 - smoothstep(0.72, 0.88, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
				soil = mix(soil, vec3(0.20, 0.15, 0.105) * (0.6 + 0.7 * grain), steep * 0.8);
			} else {
				// Gravel, a color to a lot: tan, gray, rose, brown.
				float t = placed ? 0.1 : mixed.x;
				vec3 rock = t < 0.3 ? vec3(0.275, 0.205, 0.130) : (t < 0.55 ? vec3(0.215, 0.195, 0.168) : (t < 0.8 ? vec3(0.265, 0.155, 0.105) : vec3(0.170, 0.120, 0.080)));
				soil = rock * (0.82 + 0.30 * mid) * mix(1.0, 0.45 + 1.10 * stone, 0.35 + 0.65 * near);
			}
			col = mix(soil, col * vec3(0.92, 0.88, 0.78), lush);
			if (up_close > 0.0) slope = mix(stones(p, kind == 3 ? 0.42 : 0.75) * (kind == 3 ? 0.42 : 0.22) + lumps(p, 2.1) * 0.12, slope, lush);
		} else if (kind == 4) {
			vec3 litter = mix(vec3(0.072, 0.052, 0.030), vec3(0.040, 0.047, 0.020), mid) * (0.6 + 0.8 * blade);
			vec3 yard = mix(vec3(0.115, 0.112, 0.107), vec3(0.17, 0.163, 0.15), smoothstep(0.35, 0.7, broad)) * (0.75 + 0.5 * grain);
			col = mix(col, litter, mixed.x);
			col = mix(col, yard, mixed.y);
			float steep = 1.0 - smoothstep(0.72, 0.88, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
			col = mix(col, vec3(0.27, 0.255, 0.235) * (0.6 + 0.7 * grain), steep * 0.8);
		}
		// Little light gets down between the blades and the stones.
		col *= mix(1.0, 0.38 + 1.05 * tall, sunk);
		slope = mix(slope, slope * 0.35 + clamp(leans, vec2(-1.1), vec2(1.1)) * 0.8, sunk);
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
	if (up_close > 0.0) {
		slope *= up_close * (1.0 - flooded(p, soak));
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
	}
	wetten(p, col, rough, soak);
	// Streets near the player have their snow laid over them, with the marks of plows and tyres.
	if (snow > 0.0) snowed(p, kind == 0 ? smoothstep(190.0, 240.0, dist) : (kind == 1 ? 0.62 : 1.0), col, rough);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	SPECULAR = kind == 3 || kind == 4 ? 0.12 : 0.4;
}
