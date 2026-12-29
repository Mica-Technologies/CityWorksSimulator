shader_type sky;
render_mode use_half_res_pass;
// The sky from first light to midnight: blue over haze, a sun with its glow, stars, the city's own light
// on the clouds, a layer of cumulus marched through and thin high cloud above it.
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float cover = 0.3;
uniform float gloom = 0.0;
uniform float flash = 0.0;
uniform float drift = 0.0;
uniform float veil = 0.0;       // fog between the eye and the sky
uniform vec3 mist_color = vec3(0.6);
uniform float dry = 0.0;        // desert air: deeper above, paler and warmer along the ground
uniform float dust = 0.0;       // blown up by the wind
uniform int steps = 24;        // through the clouds; 0 draws them flat
uniform sampler3D puff : repeat_enable, filter_linear_mipmap;
uniform sampler2D wisp : repeat_enable, filter_linear_mipmap;

const float LOW = 1.0;         // kilometres
const float HIGH = 2.1;

float h2(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + ivec2(4096)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) / 16777215.0;
}
float density(vec3 p, bool fine) {
	p.x += drift;
	p.z += drift * 0.4;
	float h = (p.y - LOW) / (HIGH - LOW);
	float shape = textureLod(puff, p * vec3(0.17, 0.20, 0.17), 0.0).r * 0.72 + textureLod(wisp, p.xz * 0.021, 0.0).r * 0.42;
	float need = 1.0 - cover * 0.62;
	float d = shape - need - 0.10 + 0.22 * cover;
	d -= h * h * 0.30 + 0.12 * smoothstep(0.12, 0.0, h);     // flat below, heaped above
	if (fine && d > -0.05) d -= (1.0 - textureLod(puff, p * 0.83, 0.0).r) * 0.16 + (1.0 - textureLod(puff, p * 2.9 + 0.3, 0.0).r) * 0.06 - 0.09;
	return clamp(d * 5.5, 0.0, 1.0);
}
vec3 clear(vec3 d) {
	float up = max(d.y, 0.0);
	vec3 top = mix(vec3(0.0016, 0.0024, 0.0060), vec3(0.055, 0.17, 0.46), day);
	vec3 rim = mix(vec3(0.0060, 0.0078, 0.0135), vec3(0.44, 0.58, 0.76), day);
	top = mix(top, vec3(0.0016, 0.0024, 0.0060) + vec3(0.036, 0.135, 0.42) * day, dry);
	rim = mix(rim, mix(vec3(0.0060, 0.0078, 0.0135), vec3(0.56, 0.62, 0.68), day), dry);
	rim = mix(rim, vec3(0.62, 0.52, 0.40), dust * 0.75);
	top = mix(top, vec3(0.30, 0.31, 0.33), dust * 0.55);
	float toward = max(dot(normalize(vec3(d.x, 0.0, d.z) + 0.0001), normalize(vec3(sun_dir.x, 0.0, sun_dir.z) + 0.0001)), 0.0);
	rim = mix(rim, mix(vec3(0.62, 0.38, 0.40), vec3(1.10, 0.46, 0.13), toward * toward), dusk * (0.35 + 0.65 * toward));
	top = mix(top, vec3(0.10, 0.12, 0.30), dusk * 0.5);
	vec3 c = mix(rim, top, pow(up, 0.45));
	float s = max(dot(d, sun_dir), 0.0);
	c += vec3(1.0, 0.82, 0.58) * (pow(s, 180.0) * 0.45 + pow(s, 12.0) * 0.10) * clamp(day * 2.0 + dusk, 0.0, 1.0);
	return c;
}
/// Colour and cover of the clouds along d.
vec4 clouds(vec3 d, vec2 px, int n, int nl) {
	if (d.y < 0.015) return vec4(0.0);
	float r = 40.0;      // the layer curves down to the horizon
	float b = r * d.y;
	float t0 = -b + sqrt(b * b + 2.0 * r * LOW + LOW * LOW);
	float t1 = -b + sqrt(b * b + 2.0 * r * HIGH + HIGH * HIGH);
	float dt = (t1 - t0) / float(n);
	// Spread the steps unevenly from pixel to pixel, so that no layers show.
	float t = t0 + dt * fract(52.9829189 * fract(dot(floor(px), vec2(0.06711056, 0.00583715))));
	vec3 light = mix(vec3(1.0, 0.96, 0.90), vec3(1.0, 0.50, 0.24), dusk) * mix(0.02, 1.30, day);
	vec3 shade = mix(mix(vec3(0.008, 0.009, 0.014) + vec3(0.018, 0.014, 0.010), vec3(0.36, 0.43, 0.54), day), vec3(0.34, 0.24, 0.30), dusk * 0.6);
	float mu = dot(d, sun_dir);
	float phase = 0.55 + 0.9 * pow(max(mu, 0.0), 8.0) + 0.15 * mu;
	vec3 sum = vec3(0.0);
	float left = 1.0;
	for (int i = 0; i < n && left > 0.03; i++) {
		vec3 p = d * t;
		p.y += dot(p.xz, p.xz) / (2.0 * r);
		float a = density(p, true);
		if (a > 0.0) {
			float over = 0.0;
			for (int k = 1; k <= nl; k++) over += density(p + sun_dir * 0.09 * float(k * k), k < 2) * float(k);
			float lit = exp(-over * 1.1) + 0.22 * exp(-over * 0.25);
			float h = clamp((p.y - LOW) / (HIGH - LOW), 0.0, 1.0);
			vec3 c = light * lit * phase * (1.0 - 0.45 * exp(-a * 5.0)) * (1.0 - gloom) + shade * (0.55 + 0.6 * h) * mix(1.0, 0.42, gloom);
			c += vec3(0.55, 0.62, 0.8) * flash * 0.8;
			float o = 1.0 - exp(-a * dt * 9.0);
			sum += c * o * left;
			left *= 1.0 - o;
		}
		t += dt;
	}
	float far = smoothstep(26.0, 8.0, t0);
	float cov = (1.0 - left);
	vec3 c = sum / max(cov, 0.001);
	return vec4(mix(clear(d), c, 0.35 + 0.65 * far), cov * smoothstep(0.015, 0.09, d.y));
}
void sky() {
	vec3 d = EYEDIR;
	if (AT_HALF_RES_PASS) {
		vec4 k = steps > 0 ? clouds(d, FRAGCOORD.xy, steps, 4) : vec4(0.0);
		COLOR = k.rgb;
		ALPHA = k.a;
	} else {
		vec3 c = clear(d);
		if (d.y > 0.0) {
			float dark = 1.0 - clamp(day * 3.0, 0.0, 1.0);
			if (!AT_CUBEMAP_PASS) {
				c += vec3(1.0, 0.85, 0.6) * smoothstep(0.99955, 0.9998, dot(d, sun_dir)) * 24.0 * clamp(day * 2.0 + dusk, 0.0, 1.0);
				if (dark > 0.0) {
					vec3 q = floor(d * 190.0);
					float dot_ = smoothstep(0.30, 0.05, length(fract(d * 190.0) - 0.5));
					c += vec3(0.85, 0.9, 1.0) * step(0.9965, h2(q.xy + q.z * 7.31)) * dot_ * dark * smoothstep(0.0, 0.35, d.y) * (0.08 + 0.55 * h2(q.zx));
				}
			}
			// The glow of the city on the haze.
			c += vec3(0.030, 0.022, 0.015) * dark * pow(1.0 - d.y, 6.0);
			// Thin high cloud.
			vec2 p = d.xz / (d.y + 0.12) + drift * 0.3;
			float thin = texture(wisp, p * vec2(0.05, 0.11)).r * 0.6 + texture(wisp, p * vec2(0.17, 0.36) + 0.3).r * 0.4;
			thin = smoothstep(0.50, 0.85, thin + cover * 0.12) * smoothstep(0.02, 0.25, d.y) * 0.5;
			c = mix(c, mix(vec3(0.95, 0.96, 1.0), vec3(1.0, 0.55, 0.36), dusk) * mix(0.02, 0.95, day), thin * (1.0 - gloom));
			vec4 k = AT_CUBEMAP_PASS || steps == 0 ? clouds(d, vec2(0.0), 7, 2) : HALF_RES_COLOR;
			c = mix(c * mix(1.0, 0.45, gloom), k.rgb, k.a);
			c += vec3(0.55, 0.62, 0.8) * flash * 0.25;
		} else {
			c = clear(vec3(d.x, 0.0, d.z));
			c = mix(c, mix(vec3(0.13, 0.135, 0.13), vec3(0.20, 0.155, 0.105), dry) * mix(0.10, 1.0, day), clamp(-d.y * 4.0, 0.0, 0.85)) * mix(0.95, 0.5, gloom);
		}
		// One looks up through less of it than along the ground.
		COLOR = mix(c, mist_color, veil * (1.0 - 0.30 * smoothstep(0.1, 1.0, d.y)));
	}
}
