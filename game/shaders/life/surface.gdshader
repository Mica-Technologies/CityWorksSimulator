shader_type spatial;
// World-space procedural surfaces for the buildings, so walls and floors need no UVs:
// 0 plain paint, 1 floor tile, 2 acoustic ceiling tile, 3 carpet, 4 brick, 5 concrete,
// 6 wood planks, 7 asphalt, 8 grass, 9 joinery (fine grain that moves with the object),
// 10 plaster on an outside wall, darker at its foot, 11 painted concrete block, 12 vinyl tile with its flecks.

uniform int pattern = 0;
uniform vec3 base_color : source_color = vec3(0.85);
uniform vec3 alt_color : source_color = vec3(0.6);
uniform float tile_size = 0.6;
uniform float base_roughness = 0.8;
uniform float base_metallic = 0.0;
// Rain on the ground: darker, with a sheen that gathers in the low spots.
uniform float wet = 0.0;
// The site's corner: the patterns start there.
uniform vec3 origin = vec3(0.0);
// Where two tees of a drop ceiling cross, from UV2: each room's grid is centred on it.
varying flat vec2 grid_origin;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 own_pos;
varying vec3 own_normal;

void vertex() {
	grid_origin = UV2;
	own_pos = VERTEX;
	own_normal = NORMAL;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Grout mask: 1 inside a tile, 0 on the joint. `px` is one pixel in the same units: joints thinner
// than a pixel fade into the wall instead of shimmering.
float joints_px(vec2 p, float width, vec2 px) {
	vec2 d = 0.5 - abs(fract(p) - 0.5);
	vec2 g = clamp((vec2(width) - d) / px + 0.5, 0.0, 1.0) * min(vec2(1.0), 2.0 * width / px);
	return 1.0 - max(g.x, g.y);
}

float joints(vec2 p, float width) {
	return joints_px(p, width, max(fwidth(p), vec2(0.0001)));
}

void fragment() {
	vec3 n = abs(world_normal);
	// Plane coordinates of this surface: floors use xz, walls their own plane.
	vec2 uv = n.y > 0.5 ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	vec3 col = base_color;
	float rough = base_roughness;
	if (pattern == 0) {
		col *= 0.97 + 0.03 * fbm(uv * 3.0);
	} else if (pattern == 1) {
		vec2 t = uv / tile_size;
		float m = joints(t, 0.012 / tile_size);
		float v = hash(floor(t));
		col = mix(alt_color, base_color * (0.93 + 0.07 * v) * (0.97 + 0.03 * fbm(uv * 8.0)), m);
		rough = mix(0.9, base_roughness, m);
	} else if (pattern == 2) {
		// Lay-in tiles in a white tee grid, each tile set a little above the tees: a fine shadow
		// line runs along both sides of every tee. Lines thinner than a pixel fade instead of crawling.
		vec2 t = (uv - grid_origin + origin.xz) / tile_size;
		vec2 d = (0.5 - abs(fract(t) - 0.5)) * tile_size;
		vec2 px = max(fwidth(uv), vec2(0.0001));
		vec2 tee2 = clamp((0.012 - d) / px + 0.5, 0.0, 1.0) * min(vec2(1.0), 0.024 / px);
		vec2 edge2 = clamp((0.0165 - d) / px + 0.5, 0.0, 1.0) * min(vec2(1.0), 0.033 / px);
		float tee = max(tee2.x, tee2.y);
		float edge = max(edge2.x, edge2.y) * (1.0 - tee);
		float near = clamp(0.006 / max(px.x, px.y), 0.0, 1.0);
		float speck = step(0.80, noise(uv * 110.0)) * 0.5 + step(0.86, noise(uv * vec2(38.0, 90.0))) * 0.5;
		vec3 board = base_color * (1.0 - mix(0.02, 0.16 * speck, near)) * (0.985 + 0.015 * hash(floor(t)));
		col = mix(mix(board, base_color * 0.58, edge), alt_color, tee);
		rough = 0.95;
	} else if (pattern == 3) {
		float f = fbm(uv * 40.0) * 0.6 + fbm(uv * 3.0) * 0.4;
		col = mix(base_color * 0.8, base_color * 1.1, f);
		rough = 1.0;
	} else if (pattern == 4) {
		vec2 t = uv / vec2(0.22, 0.075);
		vec2 px = max(fwidth(t), vec2(0.0001));
		t.x += 0.5 * mod(floor(t.y), 2.0);
		float m = joints_px(t, 0.035, px);
		float v = mix(hash(floor(t)), 0.5, clamp(max(px.x, px.y) * 1.6 - 0.4, 0.0, 1.0));
		col = mix(alt_color, base_color * (0.72 + 0.4 * v) * (0.9 + 0.1 * fbm(uv * 30.0)), m);
		rough = 0.9;
	} else if (pattern == 5) {
		col *= 0.85 + 0.2 * fbm(uv * 2.0) - 0.08 * step(0.75, noise(uv * 60.0));
		vec2 t = uv / tile_size;
		col *= mix(0.75, 1.0, joints(t, 0.004 / tile_size));
	} else if (pattern == 6) {
		vec2 t = uv / vec2(1.2, 0.14);
		t.x += hash(vec2(floor(t.y))) * 3.0;
		// Tight seams: 2 mm down a plank's length and 2 mm across its ends.
		vec2 f = abs(fract(t) - 0.5);
		float m = step(f.x, 0.4992) * step(f.y, 0.4930);
		float grain = fbm(vec2(uv.x * 2.0, uv.y * 60.0) + hash(floor(t)) * 10.0);
		col = mix(alt_color, base_color * (0.75 + 0.45 * grain), m);
	} else if (pattern == 7) {
		col *= 0.8 + 0.3 * fbm(uv * 6.0) + 0.15 * step(0.85, noise(uv * 120.0));
	} else if (pattern == 8) {
		float f = fbm(uv * 1.5);
		col = mix(base_color, alt_color, f) * (0.85 + 0.3 * noise(uv * 50.0));
		rough = 1.0;
	} else if (pattern == 9) {
		// Grain runs up uprights and along tops.
		vec3 o = abs(own_normal);
		vec2 g = o.y > 0.6 ? own_pos.zx : (o.x > o.z ? own_pos.zy : own_pos.xy);
		float wave = fbm(vec2(g.x * 5.0, g.y * 0.9)) * 0.10;
		float ring = 0.5 + 0.5 * sin((g.x + wave) * 95.0);
		float pores = fbm(vec2(g.x * 260.0, g.y * 7.0));
		col = mix(alt_color, base_color, clamp(0.52 + 0.14 * ring + 0.55 * (pores - 0.35), 0.0, 1.0));
	} else if (pattern == 10) {
		float fine = clamp(0.02 / max(max(fwidth(uv.x), fwidth(uv.y)), 0.0001), 0.0, 1.0);
		col = mix(alt_color, base_color, smoothstep(-0.01, 0.01, world_pos.y - 0.95));
		// Uneven where the trowel went, sandy from close by, and dusty where rain splashes it.
		col *= 0.93 + 0.12 * fbm(uv * vec2(0.55, 0.9)) + (noise(uv * 90.0) - 0.5) * 0.10 * fine;
		col = mix(col, vec3(0.42, 0.33, 0.23), 0.35 * (1.0 - smoothstep(0.0, 0.45 + 0.25 * noise(uv * 2.0), world_pos.y)));
	} else if (pattern == 11) {
		// Blocks two to one, each course half a block along from the last. The paint fills the pores and rounds the joints.
		vec2 t = uv / vec2(0.40, 0.20);
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 px = max(fwidth(uv), vec2(0.0001));
		vec2 d = (0.5 - abs(fract(t) - 0.5)) * vec2(0.40, 0.20);
		vec2 g = clamp((vec2(0.005) - d) / px + 0.5, 0.0, 1.0) * min(vec2(1.0), 0.010 / px);
		float fine = clamp(0.004 / max(px.x, px.y), 0.0, 1.0);
		col *= (0.96 + 0.05 * hash(floor(t))) * (1.0 - 0.10 * fine * step(0.70, noise(uv * 170.0)));
		col = mix(col, alt_color, max(g.x, g.y));
	} else if (pattern == 12) {
		// Its streaks lie one way in one tile and across it in the next, as they are laid.
		vec2 t = uv / tile_size;
		vec2 px = max(fwidth(uv), vec2(0.0001));
		float m = joints_px(t, 0.0015 / tile_size, px / tile_size);
		vec2 s = mod(floor(t.x) + floor(t.y), 2.0) < 0.5 ? uv : uv.yx;
		float fine = clamp(0.006 / max(px.x, px.y), 0.0, 1.0);
		float fleck = noise(s * vec2(38.0, 150.0)) - 0.5;
		col = base_color * (0.97 + 0.05 * hash(floor(t)));
		col = mix(alt_color, col * (1.0 + 0.22 * fleck * fine), m);
		// Wax, worn dull where people walk.
		rough = mix(0.9, base_roughness + 0.16 * (noise(uv * 1.3) - 0.4), m);
	}
	if (wet > 0.0) {
		float pool = smoothstep(0.45, 0.6, fbm(uv * 0.35));
		col *= mix(1.0, mix(0.62, 0.42, pool), wet);
		rough = mix(rough, mix(0.42, 0.06, pool), wet);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = base_metallic;
}
