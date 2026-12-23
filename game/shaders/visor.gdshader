shader_type canvas_item;
// What a firefighter sees: the edge of the mask, smoke before the eyes, and air that trembles with the heat.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float smoke = 0.0;
uniform float heat = 0.0;
uniform float mask = 0.0;
uniform vec4 colour : source_color = vec4(0.10, 0.095, 0.09, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 bend = vec2(noise(UV * vec2(14.0, 9.0) + vec2(0.0, TIME * 1.3)), noise(UV * vec2(11.0, 13.0) - vec2(0.0, TIME * 1.1))) - 0.5;
	vec3 c = texture(screen, SCREEN_UV + bend * 0.010 * heat).rgb;
	float drift = noise(UV * 3.0 + vec2(TIME * 0.05, TIME * 0.11)) * 0.6 + noise(UV * 7.0 - vec2(TIME * 0.09, 0.0)) * 0.4;
	c = mix(c, colour.rgb * (0.7 + 0.6 * drift), clamp(smoke * (0.72 + 0.5 * drift), 0.0, 0.97));
	vec2 q = (UV - vec2(0.5, 0.47)) * vec2(1.02, 1.12);
	float rim = smoothstep(0.50, 0.60, pow(pow(abs(q.x), 3.2) + pow(abs(q.y), 3.2), 1.0 / 3.2) + 0.03);
	c = mix(c, vec3(0.012), rim * mask);
	COLOR = vec4(c, 1.0);
}
