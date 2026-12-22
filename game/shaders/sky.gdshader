shader_type sky;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float cover = 0.3;
uniform float gloom = 0.0;
uniform float flash = 0.0;
uniform float drift = 0.0;
float h2(vec2 p) {
	// Whole-number hashing: the same corner must give the same value from every cell that shares it.
	uvec2 q = uvec2(ivec2(floor(p)) + ivec2(4096)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) / 16777215.0;
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) { s += a * vn(p); p = p * 2.03 + vec2(17.1, 9.2); a *= 0.5; }
	return s;
}
void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 top = mix(vec3(0.004, 0.006, 0.016), vec3(0.09, 0.24, 0.58), day);
	vec3 rim = mix(vec3(0.014, 0.018, 0.032), vec3(0.50, 0.64, 0.80), day);
	float toward = max(dot(normalize(vec3(d.x, 0.0, d.z) + 0.0001), normalize(vec3(sun_dir.x, 0.0, sun_dir.z) + 0.0001)), 0.0);
	rim = mix(rim, vec3(0.95, 0.42, 0.16), dusk * (0.25 + 0.75 * toward * toward));
	vec3 c = mix(rim, top, pow(up, 0.42));
	float s = dot(d, sun_dir);
	c += vec3(1.0, 0.85, 0.6) * (smoothstep(0.99955, 0.9998, s) * 12.0 + pow(max(s, 0.0), 220.0) * 0.5) * clamp(day * 2.0 + dusk, 0.0, 1.0);
	float dark = 1.0 - clamp(day * 3.0, 0.0, 1.0);
	if (dark > 0.0 && d.y > 0.0) {
		vec3 q = floor(d * 190.0);
		float r = h2(q.xy + q.z * 7.31);
		float dot_ = smoothstep(0.30, 0.05, length(fract(d * 190.0) - 0.5));
		c += vec3(0.85, 0.9, 1.0) * step(0.9965, r) * dot_ * dark * smoothstep(0.0, 0.35, up) * (0.08 + 0.55 * h2(q.zx));
		// The glow of the city on the haze.
		c += vec3(0.060, 0.042, 0.026) * dark * pow(1.0 - up, 5.0);
	}
	if (d.y > 0.0) {
		vec2 p = d.xz / (d.y + 0.16) * 1.15 + vec2(drift, drift * 0.4);
		float n = fbm(p);
		float n2 = fbm(p + normalize(sun_dir.xz + 0.001) * 0.16);
		float m = smoothstep(1.0 - cover * 0.72 - 0.14, 1.0 - cover * 0.72 + 0.20, n + 0.12) * smoothstep(0.0, 0.10, d.y);
		float lit = clamp(0.62 + (n - n2) * 2.6, 0.2, 1.0);
		vec3 cloud = mix(vec3(0.62, 0.66, 0.72), vec3(1.0, 0.98, 0.95), lit) * mix(0.018, 0.92, day);
		cloud = mix(cloud, vec3(0.95, 0.45, 0.28) * lit * 0.8, dusk * 0.7);
		cloud *= mix(1.0, 0.30, gloom);
		c = mix(c * mix(1.0, 0.45, gloom), cloud, clamp(m, 0.0, 1.0));
		c += vec3(0.55, 0.62, 0.8) * flash * (0.3 + m);
	} else {
		c = mix(rim, rim * 0.8, clamp(-d.y * 3.0, 0.0, 1.0)) * mix(0.95, 0.5, gloom);
	}
	COLOR = c;
}
