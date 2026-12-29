// Shared noise. noise_tex: R broad clouds, G fine grain, B cell edges (cracks), A streaks.
global uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
// The slopes of two reliefs: RG a fine stony grain, BA soft lumps.
global uniform sampler2D noise_n : filter_linear_mipmap_anisotropic, repeat_enable;
// How much is worked out up close: 0 plain, 1 relief and rooms behind the windows, 2 all of it.
global uniform float detail;
global uniform float night;
// How thick the fog is where lights are to glow through it.
global uniform float mist;
global uniform float wet;
// How white the city is in a winter job: 0 on every other day.
global uniform float snow;
// Where a feeder is down: x, z, radius, and 1 when it is.
global uniform vec4 outage_a;
global uniform vec4 outage_b;
// Which transformer feeds each spot of the map, and which of them have power.
global uniform sampler2D grid_ids : filter_nearest;
global uniform sampler2D grid_state : filter_nearest;
global uniform float grid_half;

float powered(vec2 p) {
	vec2 g = (p + grid_half) / (2.0 * grid_half);
	float on = 1.0;
	if (grid_half > 1.0 && g.x > 0.0 && g.y > 0.0 && g.x < 1.0 && g.y < 1.0) {
		vec2 q = texelFetch(grid_ids, ivec2(g * vec2(textureSize(grid_ids, 0))), 0).rg;
		int id = int(q.x * 255.0 + 0.5) + 256 * int(q.y * 255.0 + 0.5) - 1;
		if (id >= 0) on = texelFetch(grid_state, ivec2(id % 128, id / 128), 0).r;
	}
	return on - on * max(outage_a.w * step(distance(p, outage_a.xy), outage_a.z), outage_b.w * step(distance(p, outage_b.xy), outage_b.z));
}

float hash(vec2 q) {
	uvec2 u = uvec2(ivec2(floor(q)) + ivec2(65536)) * uvec2(1597334673u, 3812015801u);
	uint n = (u.x ^ u.y) * 1597334673u;
	return float(n >> 8u) / 16777215.0;
}
/// The slope a relief gives a surface at p, `size` metres to one repeat.
vec2 stones(vec2 p, float size) { return texture(noise_n, p / size).rg * 2.0 - 1.0; }
vec2 lumps(vec2 p, float size) { return texture(noise_n, p / size).ba * 2.0 - 1.0; }
/// The normal of a surface with a height drawn on it, from how the height changes between pixels.
vec3 embossed(vec3 n, vec3 v, float h) {
	vec3 dx = dFdx(v);
	vec3 dy = dFdy(v);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	return normalize(abs(det) * n - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
/// Mown grass, worn and dry in places.
vec3 lawn(vec2 p, float broad, float mid) {
	vec3 c = mix(vec3(0.046, 0.072, 0.020), vec3(0.082, 0.104, 0.034), mid);
	c = mix(c, vec3(0.135, 0.122, 0.062), smoothstep(0.52, 0.85, broad) * 0.55);
	float clover = smoothstep(0.60, 0.72, texture(noise_tex, p * 0.071 + 0.4).r);
	return mix(c, vec3(0.036, 0.078, 0.026), clover * 0.5);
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
/// Snow on whatever looks up: `up` is how much it does, 1 for flat ground. It fills in from the low spots.
void snowed(vec2 p, float up, inout vec3 col, inout float rough) {
	if (snow > 0.0) {
		float n = texture(noise_tex, p * 0.21).r * 0.6 + texture(noise_tex, p * 1.7).g * 0.4;
		float k = smoothstep(0.45, 0.75, up) * smoothstep(n - 0.15, n + 0.15, snow * 1.5);
		col = mix(col, vec3(0.76, 0.79, 0.84) * (0.90 + 0.16 * n), k);
		rough = mix(rough, 0.95, k);
	}
}
/// How flat standing water has made the surface.
float flooded(vec2 p, float soak) { return wet * soak * smoothstep(0.50, 0.66, texture(noise_tex, p * 0.045).r); }
