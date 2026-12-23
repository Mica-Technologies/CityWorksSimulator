shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley;
// A strip of street being paved: milled, dusty, tacked, laid and rolled, each where the machines have been.

uniform sampler2D state : filter_linear, repeat_disable;   // milled, dust, tack, laid
uniform sampler2D feel : filter_linear, repeat_disable;    // how dense, how hot, how high, how torn
uniform float cured = 0.0;                                 // the tack has gone from brown to black
varying vec2 at;                                           // metres: across, along

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = UV2;
	VERTEX.y += textureLod(feel, UV, 0.0).b * 0.1;
}

void fragment() {
	vec4 s = texture(state, UV);
	vec4 f = texture(feel, UV);
	float edge = noise(at * 7.0) * 0.24 - 0.12;
	float milled = step(0.5, s.r + edge), laid = step(0.5, s.a + edge * 0.5), tack = clamp(s.b, 0.0, 1.0);
	if (milled < 0.5 && laid < 0.5 && tack + edge < 0.3) discard;
	float far = clamp(length(VERTEX) / 26.0, 0.0, 1.0);
	float stone = mix(noise(at * 95.0), 0.5, far), big = noise(at * 9.0);
	// The drum's teeth leave lines a finger apart.
	float groove = mix(0.5 + 0.5 * sin(at.x * 390.0 + noise(vec2(at.x * 40.0, at.y * 3.0)) * 3.0), 0.5, far);
	vec3 base = milled > 0.5 ? mix(vec3(0.075, 0.072, 0.068), vec3(0.19, 0.185, 0.175), groove * 0.6 + stone * 0.4) : vec3(0.10, 0.098, 0.095) * (0.8 + 0.4 * stone);
	float rough = 0.95;
	base = mix(base, vec3(0.30, 0.28, 0.25) * (0.7 + 0.5 * big), s.g * 0.75 * milled);
	vec3 tc = mix(vec3(0.115, 0.055, 0.022), vec3(0.012, 0.011, 0.011), cured);
	float cover = clamp(tack * 1.5 - 0.25 * noise(at * 24.0), 0.0, 1.0);
	base = mix(base, tc, cover);
	rough = mix(rough, mix(0.22, 0.38, cured), cover);
	if (laid > 0.5) {
		float open_ = 1.0 - clamp((f.r * 0.3 - 0.08) / 0.18, 0.0, 1.0);     // loose mat is coarse, rolled mat is tight
		float grain = mix(0.55 + 0.45 * stone, 0.25 + 1.1 * stone * stone, open_);
		base = vec3(0.022, 0.021, 0.0205) * (0.55 + grain) * (0.9 + 0.2 * big);
		base += vec3(0.045) * f.a * step(0.55, noise(at * vec2(14.0, 2.5)));
		rough = mix(0.62, 0.46, smoothstep(0.5, 0.95, f.g)) + 0.18 * open_;
	}
	ALBEDO = base;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
