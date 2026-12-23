shader_type canvas_item;
// The picture of a detection camera: plain, thermal, or bent as an overhead lens bends it.
uniform int kind = 0;            // 0 camera, 1 thermal, 2 overhead
uniform float dirt = 0.0;
uniform float half_view = 1.309; // of the overhead lens, in radians
uniform float aspect = 1.6;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = UV;
	float rim = 1.0;
	if (kind == 2) {
		vec2 p = (UV - 0.5) * 2.0;
		p.x *= aspect;
		float r = length(p);
		rim = 1.0 - smoothstep(0.985, 1.0, r);
		float t = tan(min(r, 0.999) * half_view) / tan(half_view);
		p *= t / max(r, 0.0001);
		uv = p * 0.5 + 0.5;
	}
	vec3 c = texture(TEXTURE, uv).rgb;
	if (dirt > 0.0) {
		// Road film: everything runs together, with streaks where rain has cut through it.
		vec3 s = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 2.4;
			s += texture(TEXTURE, uv + vec2(cos(a), sin(a) * 1.6) * 0.012 * sqrt(float(i) + 1.0) * dirt).rgb;
		}
		float film = dirt * (0.62 + 0.38 * n(UV * vec2(9.0, 3.0))) * (0.75 + 0.25 * n(UV * vec2(60.0, 4.0)));
		c = mix(c, mix(s / 12.0, vec3(0.42, 0.40, 0.36), 0.72), clamp(film, 0.0, 0.97));
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	if (kind == 1) {
		c = vec3(0.10 + 0.42 * l) * vec3(0.96, 1.0, 1.04);
	} else {
		c = mix(vec3(l), c, 0.72) * 1.05;
	}
	c += (h(UV * 900.0 + fract(TIME) * 61.0) - 0.5) * 0.045;
	c *= 0.96 + 0.04 * sin(UV.y * 1500.0);
	COLOR = vec4(c * rim, 1.0);
}
